import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

NetCall _call(int i, {int bodyChars = 10}) {
  final body = 'x' * bodyChars;
  return NetCall(
    id: '$i',
    requestTime: DateTime(2026, 1, 1),
    request: NetRequest(
      method: 'POST',
      uri: Uri.parse('https://example.com/$i'),
      body: body.codeUnits,
    ),
    state: NetCallState.done,
    response: NetResponse(statusCode: 200, body: body.codeUnits),
  );
}

void main() {
  late NetInspector inspector;
  late List<String> methods;
  String? sharedText;

  void mockPlatform({bool shareThrows = false, bool clipboardThrows = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          methods.add(call.method);
          if (call.method == 'Share.invoke') {
            if (shareThrows) throw PlatformException(code: 'no');
            sharedText = call.arguments as String?;
          } else if (call.method == 'Clipboard.setData' && clipboardThrows) {
            throw PlatformException(code: 'no');
          }
          return null;
        });
  }

  setUp(() {
    inspector = NetInspector();
    methods = [];
    sharedText = null;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> openDetailMenu(WidgetTester tester, NetCall call) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CallDetailScreen(call: call, inspector: inspector),
      ),
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
  }

  group('call detail menu', () {
    testWidgets('Share cURL opens the share sheet, no SnackBar', (t) async {
      mockPlatform();
      await openDetailMenu(t, _call(1));
      await t.tap(find.text('Share cURL Command'));
      await t.pumpAndSettle();
      expect(sharedText, startsWith('curl -X POST'));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('Share HAR and text share the right content', (t) async {
      mockPlatform();
      await openDetailMenu(t, _call(1));
      await t.tap(find.text('Share HAR 1.2'));
      await t.pumpAndSettle();
      expect(sharedText, contains('"version": "1.2"'));
      await t.tap(find.byType(PopupMenuButton<String>));
      await t.pumpAndSettle();
      await t.tap(find.text('Share Plain Text Summary'));
      await t.pumpAndSettle();
      expect(sharedText, contains('NetInspector Call Log'));
    });

    testWidgets('sharing refused: copied message', (t) async {
      mockPlatform(shareThrows: true);
      await openDetailMenu(t, _call(1));
      await t.tap(find.text('Share cURL Command'));
      await t.pumpAndSettle();
      expect(find.textContaining("Sharing isn't available"), findsOneWidget);
    });

    testWidgets('sharing and copying refused: failed message', (t) async {
      mockPlatform(shareThrows: true, clipboardThrows: true);
      await openDetailMenu(t, _call(1));
      await t.tap(find.text('Share cURL Command'));
      await t.pumpAndSettle();
      expect(find.text("Couldn't share or copy"), findsOneWidget);
    });
  });

  group('calls list export menu', () {
    Future<void> openExportMenu(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: CallsScreen(inspector: inspector)),
      );
      await tester.tap(find.byTooltip('Export visible calls'));
      await tester.pumpAndSettle();
    }

    testWidgets('empty list: says there is nothing to export', (t) async {
      mockPlatform();
      await openExportMenu(t);
      await t.tap(find.text('Export Visible Calls (HAR 1.2)'));
      await t.pumpAndSettle();
      expect(find.text('No calls to export'), findsOneWidget);
      expect(methods, isNot(contains('Share.invoke')));
      expect(methods, isNot(contains('Clipboard.setData')));
    });

    testWidgets('exports the visible calls as HAR and as text', (t) async {
      mockPlatform();
      inspector.addCall(_call(1));
      inspector.addCall(_call(2));
      await openExportMenu(t);
      await t.tap(find.text('Export Visible Calls (HAR 1.2)'));
      await t.pumpAndSettle();
      expect(sharedText, contains('https://example.com/1'));
      expect(sharedText, contains('https://example.com/2'));

      await t.tap(find.byTooltip('Export visible calls'));
      await t.pumpAndSettle();
      await t.tap(find.text('Export Summary (Text)'));
      await t.pumpAndSettle();
      expect(sharedText, contains('NetInspector Export (2 calls)'));
    });

    testWidgets('too large to share: copied-too-large message', (t) async {
      mockPlatform();
      for (var i = 0; i < 600; i++) {
        inspector.addCall(_call(i, bodyChars: 1500));
      }
      await openExportMenu(t);
      await t.tap(find.text('Export Visible Calls (HAR 1.2)'));
      await t.pumpAndSettle();
      expect(find.textContaining('Too large to share'), findsOneWidget);
      expect(methods, contains('Clipboard.setData'));
      expect(methods, isNot(contains('Share.invoke')));
    });
  });

  group('settings: shake switch', () {
    const info = MethodChannel('dev.ritikpatle.net_inspector/shake_info');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(info, null);
    });

    testWidgets('no sensor: switch disabled with a hint', (t) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(info, (call) async => false);
      await t.pumpWidget(
        MaterialApp(home: SettingsScreen(inspector: inspector)),
      );
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.text('Not available on this device. Use the bubble.'),
        findsOneWidget,
      );
      final tile = t.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Shake to Open'),
      );
      expect(tile.onChanged, isNull);
    });

    testWidgets('sensor present: switch works', (t) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(info, (call) async => true);
      await t.pumpWidget(
        MaterialApp(home: SettingsScreen(inspector: inspector)),
      );
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Not available'), findsNothing);
      final tile = t.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Shake to Open'),
      );
      expect(tile.onChanged, isNotNull);
    });
  });
}
