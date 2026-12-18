import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('UI Components & Screens', () {
    late NetInspector inspector;

    setUp(() {
      inspector = NetInspector();
    });

    testWidgets(
      'G-01 & G-21 regression: App button tappable when closed and back button closes inspector',
      (tester) async {
        var appTappedCount = 0;

        await tester.pumpWidget(
          inspector.wrap(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => appTappedCount++,
                    child: const Text('Target App Button'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Tap app button when inspector is closed
        await tester.tap(find.text('Target App Button'));
        await tester.pumpAndSettle();
        expect(appTappedCount, 1);

        // Open inspector
        inspector.open();
        await tester.pumpAndSettle();
        expect(find.text('Network Calls'), findsOneWidget);

        // System back press closes inspector
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Network Calls'), findsNothing);

        // App button is tappable again
        await tester.tap(find.text('Target App Button'));
        await tester.pumpAndSettle();
        expect(appTappedCount, 2);
      },
    );

    testWidgets('CallsScreen displays captured calls and applies search', (
      tester,
    ) async {
      final req1 = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://api.example.com/users'),
      );
      final req2 = NetRequest(
        method: 'POST',
        uri: Uri.parse('https://api.example.com/orders'),
      );

      final call1 = NetCall(
        id: '1',
        requestTime: DateTime.now(),
        request: req1,
      ).markCompleted(const NetResponse(statusCode: 200));

      final call2 = NetCall(
        id: '2',
        requestTime: DateTime.now(),
        request: req2,
      ).markCompleted(const NetResponse(statusCode: 201));

      inspector.addCall(call1);
      inspector.addCall(call2);

      await tester.pumpWidget(
        MaterialApp(home: CallsScreen(inspector: inspector)),
      );

      expect(find.text('/users'), findsOneWidget);
      expect(find.text('/orders'), findsOneWidget);

      // Search for /users
      await tester.enterText(find.byType(TextField), 'users');
      await tester.pumpAndSettle();

      expect(find.text('/users'), findsOneWidget);
      expect(find.text('/orders'), findsNothing);
    });

    testWidgets('CallDetailScreen shows Overview, Request, Response tabs', (
      tester,
    ) async {
      final req = NetRequest(
        method: 'POST',
        uri: Uri.parse('https://api.example.com/login'),
        headers: const {'content-type': 'application/json'},
        body: const [123],
      );
      final resp = const NetResponse(
        statusCode: 200,
        headers: {'content-type': 'application/json'},
        body: [125],
      );

      final call = NetCall(
        id: '101',
        requestTime: DateTime.now(),
        request: req,
      ).markCompleted(resp);

      await tester.pumpWidget(
        MaterialApp(
          home: CallDetailScreen(call: call, inspector: inspector),
        ),
      );

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('https://api.example.com/login'), findsOneWidget);

      // Switch to Request tab
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();

      expect(find.text('Request Headers'), findsOneWidget);

      // Switch to Response tab
      await tester.tap(find.text('Response'));
      await tester.pumpAndSettle();

      expect(find.text('Response Headers'), findsOneWidget);
    });

    testWidgets('SettingsScreen updates settings', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(inspector: inspector)),
      );

      expect(find.text('Inspector Settings'), findsOneWidget);
      expect(find.text('Pause Capture'), findsOneWidget);

      // Tap Reset button
      await tester.tap(find.text('Reset Settings to Defaults'));
      await tester.pumpAndSettle();

      expect(find.text('Reset settings to default'), findsOneWidget);
    });

    testWidgets('StatusChip renders status correctly', (tester) async {
      final req = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://example.com'),
      );
      final call200 = NetCall(
        id: '1',
        requestTime: DateTime.now(),
        request: req,
      ).markCompleted(const NetResponse(statusCode: 200));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StatusChip(call: call200)),
        ),
      );

      expect(find.text('200'), findsOneWidget);
    });
  });
}
