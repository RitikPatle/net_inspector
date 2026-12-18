import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/widgets.dart' as widgets show runApp;
import 'package:http/http.dart' as http;

import 'capture/dio_interceptor.dart';
import 'capture/http_client.dart';
import 'capture/http_overrides_capture.dart';
import 'core/call_store.dart';
import 'core/config.dart';
import 'core/mock_rule.dart';
import 'core/models/net_call.dart';
import 'core/safety.dart';
import 'core/settings.dart';
import 'core/settings_store.dart';
import 'ui/inspector_host.dart';

/// The entry point of the inspector.
///
/// Create one in a dev entrypoint and wrap the app with it:
///
/// ```dart
/// // dev/main_dev.dart
/// void main() {
///   final inspector = NetInspector(config: const InspectorConfig());
///   inspector.captureAllHttp();
///   bootstrap(wrap: inspector.wrap);
/// }
/// ```
///
/// In release builds ([kReleaseMode]) every member is a no-op, as a second
/// line of defence in case the package is imported from production code.
///
/// The one exception is [allowInRelease]: an app's staging entry point may set
/// it to true so QA builds made with `--release` still show the inspector.
/// Never set it from code that production builds can reach.
class NetInspector {
  /// Creates an inspector with the given [config] and optional custom [callStore].
  NetInspector({
    this.config = const InspectorConfig(),
    CallStore? callStore,
    SettingsStore? settingsStore,
    this.allowInRelease = false,
    this.onInternalError,
    @visibleForTesting bool? debugIsRelease,
  }) : _isRelease = debugIsRelease ?? kReleaseMode,
       callStore = callStore ?? CallStore(maxCalls: config.maxCalls),
       settingsStore = settingsStore ?? SettingsStore(),
       _mockRules = List.from(config.mockRules);

  /// The developer defaults this inspector was created with.
  final InspectorConfig config;

  /// Whether the inspector may run in a release build (default false).
  ///
  /// Meant for a staging flavor's entry point only, so testers can use a
  /// `--release` staging build. The production entry point must not import
  /// this package at all.
  final bool allowInRelease;

  /// Called when the inspector catches one of its own errors.
  ///
  /// The inspector never lets its own errors reach your app: they are caught,
  /// and passed here (if set) and printed in debug builds. Use it to log or
  /// to fail a test, for example `onInternalError: (e, s) => fail('$e')`.
  final void Function(Object error, StackTrace stackTrace)? onInternalError;

  final bool _isRelease;

  /// True when this is a release build and [allowInRelease] is not set.
  bool get _blockedByRelease => _isRelease && !allowInRelease;

  /// In-memory store for captured network calls.
  final CallStore callStore;

  /// Disk storage manager for runtime settings.
  final SettingsStore settingsStore;

  final List<MockResponseRule> _mockRules;

  /// Active mock rules for this inspector.
  List<MockResponseRule> get mockRules => List.unmodifiable(_mockRules);

  /// Adds a mock response rule at runtime.
  void addMockRule(MockResponseRule rule) {
    if (_blockedByRelease) return;
    _mockRules.add(rule);
  }

  /// Removes a mock response rule at runtime.
  void removeMockRule(MockResponseRule rule) {
    if (_blockedByRelease) return;
    _mockRules.remove(rule);
  }

  /// Notifier for live runtime settings changes.
  final ValueNotifier<InspectorSettings> settingsNotifier =
      ValueNotifier<InspectorSettings>(const InspectorSettings());

  final GlobalKey<InspectorHostState> _hostKey =
      GlobalKey<InspectorHostState>();

  /// Effective configuration after merging runtime settings over developer defaults.
  InspectorConfig get effectiveConfig => settings.applyTo(config);

  /// Current runtime settings toggled on the settings screen.
  InspectorSettings get settings => settingsNotifier.value;

  /// Whether the inspector UI & triggers are active.
  ///
  /// False in release builds unless [allowInRelease] is set, and false when
  /// [InspectorConfig.enabled] is false.
  bool get isActive => !_blockedByRelease && effectiveConfig.enabled;

  /// Whether traffic capture is currently enabled.
  ///
  /// Returns false if [isActive] is false or if capture is paused at runtime.
  bool get isCapturing => isActive && !(settings.capturePaused ?? false);

  /// Stream emitting updated list of captured calls (newest first).
  Stream<List<NetCall>> get calls => callStore.callsStream;

  /// Current unmodifiable list of captured calls (newest first).
  List<NetCall> get currentCalls => callStore.calls;

  /// The one-line quick start: sets everything up and starts the app.
  ///
  /// ```dart
  /// void main() => NetInspector.runApp(const MyApp());
  /// ```
  ///
  /// It creates an inspector, captures all `dart:io` HTTP traffic (so Dio,
  /// `package:http` and others are seen without further wiring), loads saved
  /// settings, wraps [app] with the overlay and calls Flutter's `runApp`.
  /// Returns the inspector so you can still use it (for example
  /// `inspector.dioInterceptor()`).
  ///
  /// In a release build without [allowInRelease] this is exactly
  /// `runApp(app)`: nothing is installed.
  ///
  /// Call `WidgetsFlutterBinding.ensureInitialized()` first if you need it
  /// before this; it is called here as well.
  static Future<NetInspector> runApp(
    Widget app, {
    InspectorConfig config = const InspectorConfig(),
    bool allowInRelease = false,
    void Function(Object error, StackTrace stackTrace)? onInternalError,
  }) async {
    WidgetsFlutterBinding.ensureInitialized();
    final inspector = NetInspector(
      config: config,
      allowInRelease: allowInRelease,
      onInternalError: onInternalError,
    );
    if (inspector._blockedByRelease) {
      widgets.runApp(app);
      return inspector;
    }
    inspector.captureAllHttp();
    await inspector.initSettings();
    widgets.runApp(inspector.wrap(app));
    return inspector;
  }

  /// Installs global `HttpOverrides` hook capturing all `dart:io` `HttpClient` calls.
  ///
  /// No-op in release mode (unless [allowInRelease]).
  void captureAllHttp() {
    if (_blockedByRelease) return;
    runSafely(
      this,
      'captureAllHttp',
      () => CapturingHttpOverrides.install(this),
    );
  }

  /// Removes the global `HttpOverrides` hook.
  void stopCapturingAllHttp() {
    if (_blockedByRelease) return;
    runSafely(this, 'stopCapturingAllHttp', CapturingHttpOverrides.uninstall);
  }

  /// Returns a Dio [dio.Interceptor] bound to this inspector.
  dio.Interceptor dioInterceptor() {
    return NetInspectorDioInterceptor(this);
  }

  /// Returns an [http.BaseClient] wrapper bound to this inspector.
  http.BaseClient httpClient([http.Client? inner]) {
    return NetInspectorHttpClient(this, inner);
  }

  /// Opens the inspector UI screen over the app.
  ///
  /// No-op if [isActive] is false or the UI is already open.
  void open() {
    if (!isActive) return;
    runSafely(this, 'open', () => _hostKey.currentState?.open());
  }

  /// Closes the inspector UI screen if open.
  ///
  /// No-op in release mode.
  void close() {
    if (_blockedByRelease) return;
    runSafely(this, 'close', () => _hostKey.currentState?.close());
  }

  /// Loads saved runtime settings from disk.
  Future<void> initSettings() async {
    if (!config.persistSettings || _blockedByRelease) return;
    try {
      settingsNotifier.value = await settingsStore.load();
    } catch (error, stackTrace) {
      // Unreadable settings file: keep the defaults.
      reportInternalError(this, 'initSettings', error, stackTrace);
    }
  }

  /// Updates runtime [settings] and notifies listeners.
  Future<void> updateSettings(InspectorSettings newSettings) async {
    if (_blockedByRelease) return;
    settingsNotifier.value = newSettings;
    if (config.persistSettings) {
      try {
        await settingsStore.save(newSettings);
      } catch (error, stackTrace) {
        // The change still applies for this run; it just isn't saved.
        reportInternalError(this, 'updateSettings', error, stackTrace);
      }
    }
  }

  /// Manually records a network call into the store.
  ///
  /// No-op if [isCapturing] is false.
  void addCall(NetCall call) {
    if (!isCapturing) return;
    runSafely(this, 'addCall', () => callStore.add(call));
  }

  /// Updates an existing call in the store.
  ///
  /// No-op if [isCapturing] is false.
  void updateCall(NetCall call) {
    if (!isCapturing) return;
    runSafely(this, 'updateCall', () => callStore.update(call));
  }

  /// Clears all captured calls from memory.
  void clear() {
    if (_blockedByRelease) return;
    runSafely(this, 'clear', callStore.clear);
  }

  /// Wraps the root widget of the app with the inspector overlay.
  ///
  /// Pass this to your app's startup code, for example
  /// `bootstrap(wrap: inspector.wrap)`.
  Widget wrap(Widget app) {
    if (!isActive) return app;
    return runSafely(
          this,
          'wrap',
          () => InspectorHost(key: _hostKey, inspector: this, child: app),
        ) ??
        app;
  }
}
