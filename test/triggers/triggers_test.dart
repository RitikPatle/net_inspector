import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    const infoChannel = MethodChannel(
      'dev.ritikpatle.net_inspector/shake_info',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(infoChannel, (MethodCall call) async {
          if (call.method == 'isAvailable') return true;
          return false;
        });
  });

  group('Triggers & ShakeDetector', () {
    late NetInspector inspector;

    setUp(() {
      inspector = NetInspector();
    });

    test('ShakeDetector handles availability and debug events', () async {
      var shaken = false;
      final controller = StreamController<Object?>.broadcast();

      final detector = ShakeDetector(
        onShake: () => shaken = true,
        debugIsAvailable: () async => true,
        debugEvents: controller.stream,
      );

      await detector.startListening();
      expect(detector.isListening, isTrue);

      controller.add('listening');
      await Future<void>.delayed(Duration.zero);
      expect(detector.availability, ShakeAvailability.available);

      controller.add('shake');
      await Future<void>.delayed(Duration.zero);
      expect(shaken, isTrue);

      detector.stopListening();
      await controller.close();
    });

    testWidgets('InspectorBubble displays call count and responds to tap', (
      tester,
    ) async {
      var tapped = false;
      final req = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://example.com'),
      );
      inspector.addCall(
        NetCall(id: '1', requestTime: DateTime.now(), request: req),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                InspectorBubble(
                  inspector: inspector,
                  onTap: () => tapped = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(InspectorBubble), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.byType(InspectorBubble));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });

    testWidgets('InspectorHost responds to open() and close() from code', (
      tester,
    ) async {
      await tester.pumpWidget(
        inspector.wrap(
          const MaterialApp(home: Scaffold(body: Text('App Content'))),
        ),
      );

      expect(find.text('App Content'), findsOneWidget);

      inspector.open();
      await tester.pumpAndSettle();

      expect(find.text('Network Calls'), findsOneWidget);

      inspector.close();
      await tester.pumpAndSettle();

      expect(find.text('Network Calls'), findsNothing);
    });
  });
}
