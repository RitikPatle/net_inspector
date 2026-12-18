import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../net_inspector.dart';
import '../triggers/floating_bubble.dart';
import '../triggers/shake_detector.dart';
import 'app_theme.dart';
import 'screens/calls_screen.dart';
import 'theme.dart';

/// Overlay host widget wrapping the target app.
///
/// Provides an isolated [Navigator], [Theme], and [Localizations] above the app root,
/// allowing the inspector UI to open without requiring a `navigatorKey` or MaterialApp.
class InspectorHost extends StatefulWidget {
  /// Creates an inspector host wrapping [child].
  const InspectorHost({
    required this.inspector,
    required this.child,
    super.key,
  });

  /// The active inspector instance.
  final NetInspector inspector;

  /// The app root widget.
  final Widget child;

  @override
  State<InspectorHost> createState() => InspectorHostState();

  /// Looks up the nearest [InspectorHostState] in the widget tree.
  static InspectorHostState? of(BuildContext context) {
    return context.findAncestorStateOfType<InspectorHostState>();
  }
}

/// State for [InspectorHost] allowing opening and closing the inspector UI.
class InspectorHostState extends State<InspectorHost>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _innerNavigatorKey =
      GlobalKey<NavigatorState>();

  final GlobalKey _appKey = GlobalKey();

  ShakeDetector? _shakeDetector;
  bool _isOpen = false;
  ThemeData? _appTheme;

  /// Whether the inspector screen is currently displayed.
  bool get isOpen => _isOpen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.inspector.settingsNotifier.addListener(_onSettingsChanged);
    widget.inspector.initSettings();
    _initTriggers();
  }

  @override
  void didUpdateWidget(InspectorHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inspector != widget.inspector) {
      oldWidget.inspector.settingsNotifier.removeListener(_onSettingsChanged);
      widget.inspector.settingsNotifier.addListener(_onSettingsChanged);
    }
    _initTriggers();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.inspector.settingsNotifier.removeListener(_onSettingsChanged);
    _shakeDetector?.stopListening();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _shakeDetector?.stopListening();
    } else if (state == AppLifecycleState.resumed) {
      _initTriggers();
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (_isOpen) {
      final innerState = _innerNavigatorKey.currentState;
      if (innerState != null && innerState.canPop()) {
        innerState.pop();
        return true;
      }
      close();
      return true;
    }
    return super.didPopRoute();
  }

  @override
  void didChangePlatformBrightness() {
    // The app re-themes on the next frame; read it after that.
    if (!_isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isOpen) setState(_readAppTheme);
    });
  }

  /// Copies the app's current theme (null: use the inspector's own).
  void _readAppTheme() {
    _appTheme = widget.inspector.effectiveConfig.followAppTheme
        ? AppThemeResolver.resolve(_appKey.currentContext as Element?)
        : null;
  }

  void _onSettingsChanged() {
    if (mounted) {
      _initTriggers();
      setState(() {});
    }
  }

  void _initTriggers() {
    final effectiveConfig = widget.inspector.effectiveConfig;
    if (widget.inspector.isActive && effectiveConfig.shakeToOpen) {
      if (_shakeDetector == null) {
        _shakeDetector = ShakeDetector(onShake: open);
        unawaited(_shakeDetector!.startListening());
      } else if (!_shakeDetector!.isListening) {
        unawaited(_shakeDetector!.startListening());
      }
    } else {
      _shakeDetector?.stopListening();
    }
  }

  /// Opens the inspector UI screen over the app.
  void open() {
    if (_isOpen) return;
    setState(() {
      _readAppTheme();
      _isOpen = true;
    });
  }

  /// Closes the inspector UI screen if open.
  void close() {
    if (!_isOpen) return;
    setState(() {
      _isOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveConfig = widget.inspector.effectiveConfig;
    final isDark =
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          KeyedSubtree(key: _appKey, child: widget.child),
          if (widget.inspector.isActive && effectiveConfig.enabled) ...[
            if (_isOpen)
              Positioned.fill(
                child: MaterialApp(
                  navigatorKey: _innerNavigatorKey,
                  debugShowCheckedModeBanner: false,
                  theme:
                      _appTheme ??
                      (isDark
                          ? InspectorTheme.darkTheme
                          : InspectorTheme.lightTheme),
                  home: CallsScreen(inspector: widget.inspector),
                ),
              ),
            if (effectiveConfig.showFloatingBubble && !_isOpen)
              InspectorBubble(inspector: widget.inspector, onTap: open),
          ],
        ],
      ),
    );
  }
}
