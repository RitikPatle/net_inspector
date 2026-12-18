import 'package:flutter/foundation.dart';

import 'config.dart';

/// Runtime settings toggled by the user on the inspector's settings screen.
@immutable
class InspectorSettings {
  /// Creates runtime settings.
  const InspectorSettings({
    this.enabled,
    this.shakeToOpen,
    this.showFloatingBubble,
    this.headerVisibility,
    this.capturePaused,
  });

  /// Deserializes settings from a JSON map.
  factory InspectorSettings.fromJson(Map<String, dynamic> json) {
    HeaderVisibility? visibility;
    final visStr = json['headerVisibility'] as String?;
    if (visStr != null) {
      for (final v in HeaderVisibility.values) {
        if (v.name == visStr) {
          visibility = v;
          break;
        }
      }
    }

    return InspectorSettings(
      enabled: json['enabled'] as bool?,
      shakeToOpen: json['shakeToOpen'] as bool?,
      showFloatingBubble: json['showFloatingBubble'] as bool?,
      headerVisibility: visibility,
      capturePaused: json['capturePaused'] as bool?,
    );
  }

  /// Master enable switch override.
  final bool? enabled;

  /// Shake-to-open gesture switch override.
  final bool? shakeToOpen;

  /// Floating bubble UI widget switch override.
  final bool? showFloatingBubble;

  /// Header visibility mode override (show, mask, hide).
  final HeaderVisibility? headerVisibility;

  /// Whether traffic capture is temporarily paused at runtime.
  final bool? capturePaused;

  /// Applies non-null runtime setting overrides onto [config].
  InspectorConfig applyTo(InspectorConfig config) {
    return config.copyWith(
      enabled: config.enabled,
      shakeToOpen: shakeToOpen ?? config.shakeToOpen,
      showFloatingBubble: showFloatingBubble ?? config.showFloatingBubble,
      headerVisibility: headerVisibility ?? config.headerVisibility,
    );
  }

  /// Serializes non-null settings to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      if (enabled != null) 'enabled': enabled,
      if (shakeToOpen != null) 'shakeToOpen': shakeToOpen,
      if (showFloatingBubble != null) 'showFloatingBubble': showFloatingBubble,
      if (headerVisibility != null) 'headerVisibility': headerVisibility!.name,
      if (capturePaused != null) 'capturePaused': capturePaused,
    };
  }

  /// Returns a copy of these settings with overridden fields.
  InspectorSettings copyWith({
    bool? enabled,
    bool? shakeToOpen,
    bool? showFloatingBubble,
    HeaderVisibility? headerVisibility,
    bool? capturePaused,
  }) {
    return InspectorSettings(
      enabled: enabled ?? this.enabled,
      shakeToOpen: shakeToOpen ?? this.shakeToOpen,
      showFloatingBubble: showFloatingBubble ?? this.showFloatingBubble,
      headerVisibility: headerVisibility ?? this.headerVisibility,
      capturePaused: capturePaused ?? this.capturePaused,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InspectorSettings &&
          other.enabled == enabled &&
          other.shakeToOpen == shakeToOpen &&
          other.showFloatingBubble == showFloatingBubble &&
          other.headerVisibility == headerVisibility &&
          other.capturePaused == capturePaused;

  @override
  int get hashCode => Object.hash(
    enabled,
    shakeToOpen,
    showFloatingBubble,
    headerVisibility,
    capturePaused,
  );
}
