import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('InspectorSettings', () {
    test('serializes and deserializes to/from json correctly', () {
      const settings = InspectorSettings(
        enabled: false,
        shakeToOpen: false,
        showFloatingBubble: true,
        headerVisibility: HeaderVisibility.hide,
        capturePaused: true,
      );

      final json = settings.toJson();
      final restored = InspectorSettings.fromJson(json);

      expect(restored, settings);
    });

    test('applies non-null settings over config', () {
      const config = InspectorConfig(
        enabled: true,
        shakeToOpen: true,
        headerVisibility: HeaderVisibility.mask,
      );

      const settings = InspectorSettings(
        shakeToOpen: false,
        headerVisibility: HeaderVisibility.show,
      );

      final updatedConfig = settings.applyTo(config);

      expect(updatedConfig.enabled, isTrue);
      expect(updatedConfig.shakeToOpen, isFalse);
      expect(updatedConfig.headerVisibility, HeaderVisibility.show);
    });
  });
}
