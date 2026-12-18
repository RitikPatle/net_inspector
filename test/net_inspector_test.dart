import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('NetInspector', () {
    test('is active by default outside release builds', () {
      expect(NetInspector().isActive, isTrue);
    });

    test('is inactive when disabled in config', () {
      final inspector = NetInspector(
        config: const InspectorConfig(enabled: false),
      );
      expect(inspector.isActive, isFalse);
    });

    test('keeps the config it was given', () {
      const config = InspectorConfig(shakeToOpen: false);
      expect(NetInspector(config: config).config, config);
    });

    testWidgets('wrap returns a widget that renders the app', (tester) async {
      final inspector = NetInspector();
      await tester.pumpWidget(
        inspector.wrap(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: Text('app'),
          ),
        ),
      );
      expect(find.text('app'), findsOneWidget);
    });
  });
}
