// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Availability state of shake detection on the current device or platform.
enum ShakeAvailability {
  /// Availability is unknown (not yet checked).
  unknown,

  /// Shake detection is available and working.
  available,

  /// Device sensors or native plugin are unavailable.
  unavailable,

  /// Platform does not support shake detection (e.g. Web or Desktop).
  unsupported,
}

/// Listens to native shake events and triggers [onShake] when shaken.
class ShakeDetector {
  /// Creates a shake detector.
  ShakeDetector({
    required this.onShake,
    this.shakeThresholdGravity = 1.8,
    this.shakeDebounceTimeMs = 500,
    @visibleForTesting Stream<Object?>? debugEvents,
    @visibleForTesting Future<bool> Function()? debugIsAvailable,
  }) : _debugEvents = debugEvents,
       _debugIsAvailable = debugIsAvailable;

  /// Callback executed when a shake gesture is detected.
  final VoidCallback onShake;

  /// Acceleration threshold in g-force multiples.
  final double shakeThresholdGravity;

  /// Minimum time between shake triggers in milliseconds.
  final int shakeDebounceTimeMs;

  final Stream<Object?>? _debugEvents;
  final Future<bool> Function()? _debugIsAvailable;

  static const MethodChannel _infoChannel = MethodChannel(
    'dev.ritikpatle.net_inspector/shake_info',
  );
  static const EventChannel _shakeChannel = EventChannel(
    'dev.ritikpatle.net_inspector/shake',
  );

  StreamSubscription<Object?>? _subscription;
  int _session = 0;
  int _lastShakeTime = 0;
  bool _isListening = false;
  ShakeAvailability _availability = ShakeAvailability.unknown;

  /// Whether the detector is currently listening.
  bool get isListening => _isListening;

  /// Availability status of shake detection on this device.
  ShakeAvailability get availability => _availability;

  /// Whether this platform can detect shakes at all (Android and iOS only).
  static bool get _platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Asks the native side whether a motion sensor exists. Never throws.
  static Future<bool> _askNativeIsAvailable() async {
    try {
      return await _infoChannel.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      // MissingPluginException (no plugin), PlatformException, anything else.
      return false;
    }
  }

  /// Whether shake detection can work on this device. Never throws.
  ///
  /// `false` on web, desktop, when the native plugin is missing and on devices
  /// without a motion sensor. The settings screen uses it to disable the
  /// "Shake to Open" switch.
  static Future<bool> isSupportedOnThisDevice() async {
    if (!_platformSupported) return false;
    return _askNativeIsAvailable();
  }

  /// Starts checking availability and listening to shake events.
  ///
  /// Never throws. If [stopListening] is called while this is still checking
  /// the sensor, listening is not started.
  Future<void> startListening() async {
    if (_isListening) return;
    _isListening = true;
    final session = ++_session;

    if (!_platformSupported) {
      _availability = ShakeAvailability.unsupported;
      _isListening = false;
      return;
    }

    bool isAvailable = false;
    final customIsAvailable = _debugIsAvailable;
    if (customIsAvailable != null) {
      try {
        isAvailable = await customIsAvailable();
      } catch (_) {}
    } else {
      isAvailable = await _askNativeIsAvailable();
    }

    // Stopped (or stopped and restarted) while we were waiting.
    if (session != _session) return;

    if (!isAvailable) {
      _availability = ShakeAvailability.unavailable;
      _isListening = false;
      return;
    }

    final eventStream =
        _debugEvents ??
        _shakeChannel.receiveBroadcastStream({
          'thresholdG': shakeThresholdGravity,
          'debounceMs': shakeDebounceTimeMs,
        });

    try {
      _subscription = eventStream.listen(
        (event) {
          if (event == 'listening') {
            _availability = ShakeAvailability.available;
          } else if (event == 'unavailable') {
            _availability = ShakeAvailability.unavailable;
            stopListening();
          } else if (event == 'shake') {
            final now = DateTime.now().millisecondsSinceEpoch;
            if (now - _lastShakeTime >= shakeDebounceTimeMs) {
              _lastShakeTime = now;
              try {
                onShake();
              } catch (_) {}
            }
          }
        },
        onError: (Object error) {
          _availability = ShakeAvailability.unavailable;
          stopListening();
        },
        cancelOnError: false,
      );
    } catch (_) {
      _availability = ShakeAvailability.unavailable;
      _isListening = false;
    }
  }

  /// Stops listening to shake events.
  void stopListening() {
    _session++;
    _isListening = false;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
