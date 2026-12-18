// Regression tests (inspector host, settings, UI masking) for the fixes
// verified in the 2026-12-17 audit passes (tracker items G-07, G-21b, G-22,
// G-22b, G-23, G-26).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

const _testConfig = InspectorConfig(shakeToOpen: false, persistSettings: false);

Widget _app() => const MaterialApp(home: Scaffold(body: Text('APP')));

NetCall _callWithJsonBody(String json) {
  return NetCall(
    id: 'masking',
    requestTime: DateTime(2026),
    request: NetRequest(
      method: 'POST',
      uri: Uri.parse('https://api.example.com/login'),
      headers: const {'content-type': 'application/json'},
      body: utf8.encode(json),
    ),
  ).markCompleted(const NetResponse(statusCode: 200));
}

void main() {
  group('Inspector host and settings (G-21b, G-22, G-22b, G-23)', () {
    testWidgets('pausing capture keeps the inspector open and shows a banner', (
      tester,
    ) async {
      final inspector = NetInspector(config: _testConfig);
      await tester.pumpWidget(inspector.wrap(_app()));
      inspector.open();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(find.text('Inspector Settings'), findsOneWidget);
      expect(inspector.isActive, isTrue);
      expect(inspector.isCapturing, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Traffic capture is currently paused'), findsOneWidget);
    });

    test('calls are ignored while capture is paused', () async {
      final inspector = NetInspector(config: _testConfig);
      await inspector.updateSettings(
        const InspectorSettings(capturePaused: true),
      );
      inspector.addCall(
        NetCall(
          id: 'paused',
          requestTime: DateTime(2026),
          request: NetRequest(method: 'GET', uri: Uri.parse('https://a.b/')),
        ),
      );
      expect(inspector.currentCalls, isEmpty);
    });

    testWidgets(
      'back on an inner inspector page returns to the list, then closes',
      (tester) async {
        final inspector = NetInspector(config: _testConfig);
        await tester.pumpWidget(inspector.wrap(_app()));
        inspector.open();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Inspector Settings'), findsNothing);
        expect(find.text('Network Calls'), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Network Calls'), findsNothing);
        expect(find.text('APP'), findsOneWidget);
      },
    );

    testWidgets('bubble is hidden while open and follows live settings', (
      tester,
    ) async {
      final inspector = NetInspector(config: _testConfig);
      await tester.pumpWidget(inspector.wrap(_app()));
      expect(find.byType(InspectorBubble), findsOneWidget);

      inspector.open();
      await tester.pumpAndSettle();
      expect(find.byType(InspectorBubble), findsNothing);

      inspector.close();
      await tester.pumpAndSettle();
      expect(find.byType(InspectorBubble), findsOneWidget);

      // Turning the bubble off applies without rebuilding the app.
      await inspector.updateSettings(
        const InspectorSettings(showFloatingBubble: false),
      );
      await tester.pump();
      expect(find.byType(InspectorBubble), findsNothing);
    });

    test('a new inspector restores settings saved by a previous one', () async {
      final dir = await Directory.systemTemp.createTemp('net_inspector_');
      addTearDown(() => dir.delete(recursive: true));

      final first = NetInspector(
        settingsStore: SettingsStore(directoryPath: dir.path),
      );
      await first.updateSettings(
        const InspectorSettings(showFloatingBubble: false, capturePaused: true),
      );

      final second = NetInspector(
        settingsStore: SettingsStore(directoryPath: dir.path),
      );
      await second.initSettings();
      expect(second.effectiveConfig.showFloatingBubble, isFalse);
      expect(second.isCapturing, isFalse);
      expect(second.isActive, isTrue);
    });

    test(
      'a saved legacy "enabled: false" cannot disable the inspector',
      () async {
        final dir = await Directory.systemTemp.createTemp('net_inspector_');
        addTearDown(() => dir.delete(recursive: true));
        File('${dir.path}/net_inspector_settings.json')
            .writeAsStringSync('{"enabled": false}');

        final inspector = NetInspector(
          settingsStore: SettingsStore(directoryPath: dir.path),
        );
        await inspector.initSettings();
        expect(inspector.isActive, isTrue);
      },
    );
  });

  group('Body masking in the UI (G-07)', () {
    const json = '{"user":"ritik","password":"secret-123"}';

    Future<void> openRequestTab(
      WidgetTester tester,
      NetInspector inspector,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CallDetailScreen(
            call: _callWithJsonBody(json),
            inspector: inspector,
          ),
        ),
      );
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();
    }

    testWidgets('mask mode hides redacted body keys', (tester) async {
      final inspector = NetInspector(config: _testConfig);
      await openRequestTab(tester, inspector);
      expect(find.text('"secret-123"'), findsNothing);
      expect(find.text('"${InspectorConfig.mask}"'), findsOneWidget);
    });

    testWidgets('show mode displays the real value', (tester) async {
      final inspector = NetInspector(
        config: _testConfig.copyWith(headerVisibility: HeaderVisibility.show),
      );
      await openRequestTab(tester, inspector);
      expect(find.text('"secret-123"'), findsOneWidget);
    });
  });
}
