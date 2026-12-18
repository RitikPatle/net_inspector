import 'package:flutter/foundation.dart';

import 'mock_rule.dart';

/// How request and response headers are shown in the inspector.
enum HeaderVisibility {
  /// Show every header and value as captured.
  show,

  /// Show every header, but replace the values of sensitive headers
  /// (see [InspectorConfig.sensitiveHeaders]) with a mask.
  mask,

  /// Hide the headers section completely.
  hide,
}

/// Developer defaults for a `NetInspector`.
///
/// Users can change some of these at runtime from the inspector's settings
/// screen. Those runtime changes override the values given here.
@immutable
class InspectorConfig {
  /// Creates a configuration. Every argument has a safe default.
  const InspectorConfig({
    this.enabled = true,
    this.shakeToOpen = true,
    this.showFloatingBubble = true,
    this.headerVisibility = HeaderVisibility.mask,
    this.sensitiveHeaders = defaultSensitiveHeaders,
    this.redactBodyKeys = defaultRedactBodyKeys,
    this.maxCalls = 500,
    this.maxBodyBytes = 1024 * 1024,
    this.persistSettings = true,
    this.mockRules = const [],
    this.followAppTheme = true,
  }) : assert(maxCalls > 0, 'maxCalls must be greater than 0'),
       assert(maxBodyBytes >= 0, 'maxBodyBytes must not be negative');

  /// Headers masked by default when [headerVisibility] is
  /// [HeaderVisibility.mask], and in every export. Compared case-insensitively.
  static const Set<String> defaultSensitiveHeaders = {
    'authorization',
    'proxy-authorization',
    'cookie',
    'set-cookie',
    'x-api-key',
    'x-auth-token',
  };

  /// JSON body keys masked by default in the UI and in every export.
  /// Compared case-insensitively.
  static const Set<String> defaultRedactBodyKeys = {
    'password',
    'token',
    'access_token',
    'refresh_token',
    'secret',
    'client_secret',
  };

  /// The text shown in place of a masked value.
  static const String mask = '••••••';

  /// Master switch. When false, nothing is captured and no UI is shown.
  final bool enabled;

  /// Whether the inspector screens use the host app's colours, fonts and
  /// light or dark mode (true, the default), or the inspector's own theme.
  final bool followAppTheme;

  /// Whether shaking the device opens the inspector.
  final bool shakeToOpen;

  /// Whether a draggable floating bubble is shown over the app.
  final bool showFloatingBubble;

  /// How headers are shown: show, mask or hide.
  final HeaderVisibility headerVisibility;

  /// Header names treated as sensitive. Compared case-insensitively.
  final Set<String> sensitiveHeaders;

  /// JSON body keys treated as sensitive. Compared case-insensitively.
  final Set<String> redactBodyKeys;

  /// The most calls kept in memory. The oldest call is dropped first.
  final int maxCalls;

  /// The most bytes of each request or response body kept for display.
  /// Larger bodies are cut off and marked as truncated.
  final int maxBodyBytes;

  /// Whether changes made on the settings screen are remembered between launches.
  final bool persistSettings;

  /// Active list of mock response and latency rules.
  final List<MockResponseRule> mockRules;

  /// Whether [headerName] is in [sensitiveHeaders], ignoring case.
  bool isSensitiveHeader(String headerName) {
    final name = headerName.toLowerCase();
    return sensitiveHeaders.any((h) => h.toLowerCase() == name);
  }

  /// Whether [key] is in [redactBodyKeys], ignoring case.
  bool isRedactedBodyKey(String key) {
    final name = key.toLowerCase();
    return redactBodyKeys.any((k) => k.toLowerCase() == name);
  }

  /// Returns a copy with the given fields replaced.
  InspectorConfig copyWith({
    bool? enabled,
    bool? shakeToOpen,
    bool? showFloatingBubble,
    HeaderVisibility? headerVisibility,
    Set<String>? sensitiveHeaders,
    Set<String>? redactBodyKeys,
    int? maxCalls,
    int? maxBodyBytes,
    bool? persistSettings,
    List<MockResponseRule>? mockRules,
    bool? followAppTheme,
  }) {
    return InspectorConfig(
      enabled: enabled ?? this.enabled,
      shakeToOpen: shakeToOpen ?? this.shakeToOpen,
      showFloatingBubble: showFloatingBubble ?? this.showFloatingBubble,
      headerVisibility: headerVisibility ?? this.headerVisibility,
      sensitiveHeaders: sensitiveHeaders ?? this.sensitiveHeaders,
      redactBodyKeys: redactBodyKeys ?? this.redactBodyKeys,
      maxCalls: maxCalls ?? this.maxCalls,
      maxBodyBytes: maxBodyBytes ?? this.maxBodyBytes,
      persistSettings: persistSettings ?? this.persistSettings,
      mockRules: mockRules ?? this.mockRules,
      followAppTheme: followAppTheme ?? this.followAppTheme,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InspectorConfig &&
          other.enabled == enabled &&
          other.shakeToOpen == shakeToOpen &&
          other.showFloatingBubble == showFloatingBubble &&
          other.headerVisibility == headerVisibility &&
          setEquals(other.sensitiveHeaders, sensitiveHeaders) &&
          setEquals(other.redactBodyKeys, redactBodyKeys) &&
          other.maxCalls == maxCalls &&
          other.maxBodyBytes == maxBodyBytes &&
          other.persistSettings == persistSettings &&
          listEquals(other.mockRules, mockRules) &&
          other.followAppTheme == followAppTheme;

  @override
  int get hashCode => Object.hash(
    enabled,
    shakeToOpen,
    showFloatingBubble,
    headerVisibility,
    Object.hashAllUnordered(sensitiveHeaders),
    Object.hashAllUnordered(redactBodyKeys),
    maxCalls,
    maxBodyBytes,
    persistSettings,
    Object.hashAll(mockRules),
    followAppTheme,
  );
}
