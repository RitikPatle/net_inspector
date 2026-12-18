import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

NetCall _call(
  String path, {
  int? status,
  String method = 'GET',
  Map<String, String> responseHeaders = const {},
  String? responseBody,
}) {
  return NetCall(
    id: path,
    requestTime: DateTime(2026),
    request: NetRequest(
      method: method,
      uri: Uri.parse('https://api.example.com$path'),
      headers: const {'accept': 'application/json'},
    ),
    state: status == null ? NetCallState.pending : NetCallState.done,
    duration: const Duration(milliseconds: 120),
    response: status == null
        ? null
        : NetResponse(
            statusCode: status,
            headers: responseHeaders,
            body: responseBody?.codeUnits,
          ),
  );
}

void main() {
  late NetInspector inspector;

  setUp(() => inspector = NetInspector());

  group('pill', () {
    testWidgets('shows passed, unusual and failed counts', (tester) async {
      final handle = tester.ensureSemantics();
      inspector.addCall(_call('/a', status: 200));
      inspector.addCall(_call('/b', status: 201));
      inspector.addCall(_call('/c', status: 302));
      inspector.addCall(_call('/d', status: 500));
      inspector.addCall(_call('/e', status: 404));
      inspector.addCall(_call('/f', status: 404));

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Stack(
              children: [InspectorBubble(inspector: inspector, onTap: () {})],
            ),
          ),
        ),
      );

      expect(find.text('2'), findsOneWidget); // passed
      expect(find.text('1'), findsOneWidget); // unusual
      expect(find.text('3'), findsOneWidget); // failed
      expect(
        find.bySemanticsLabel(
          'Network inspector: 2 passed, 1 unusual, 3 failed',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.bug_report), findsOneWidget);
      handle.dispose();
    });

    testWidgets('updates live and shows pending only when there are some', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Stack(
              children: [InspectorBubble(inspector: inspector, onTap: () {})],
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.hourglass_top), findsNothing);

      inspector.addCall(_call('/slow'));
      await tester.pump(); // the event arrives
      await tester.pump(); // and the pill rebuilds
      expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
    });
  });

  group('filter chips', () {
    Future<void> openList(WidgetTester tester) async {
      inspector.addCall(_call('/ok', status: 200));
      inspector.addCall(_call('/missing', status: 404));
      inspector.addCall(_call('/boom', status: 500, method: 'POST'));
      await tester.pumpWidget(
        MaterialApp(home: CallsScreen(inspector: inspector)),
      );
    }

    testWidgets('status chips show counts and filter the list', (tester) async {
      await openList(tester);
      expect(find.text('All 3'), findsOneWidget);
      expect(find.text('2xx 1'), findsOneWidget);
      expect(find.text('4xx 1'), findsOneWidget);
      expect(find.text('Errors 2'), findsOneWidget);

      await tester.tap(find.text('4xx 1'));
      await tester.pump();
      expect(find.text('/missing'), findsOneWidget);
      expect(find.text('/ok'), findsNothing);
      expect(find.text('/boom'), findsNothing);

      await tester.tap(find.text('Errors 2'));
      await tester.pump();
      expect(find.text('/missing'), findsOneWidget);
      expect(find.text('/boom'), findsOneWidget);
      expect(find.text('/ok'), findsNothing);

      await tester.tap(find.text('All 3'));
      await tester.pump();
      expect(find.text('/ok'), findsOneWidget);
    });

    testWidgets('method chips filter the list', (tester) async {
      await openList(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'POST'));
      await tester.pump();
      expect(find.text('/boom'), findsOneWidget);
      expect(find.text('/ok'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Any method'));
      await tester.pump();
      expect(find.text('/ok'), findsOneWidget);
    });

    testWidgets('chip counts follow new calls', (tester) async {
      await openList(tester);
      inspector.addCall(_call('/again', status: 200));
      await tester.pump();
      expect(find.text('2xx 2'), findsOneWidget);
    });
  });

  group('detail page', () {
    Future<void> openDetail(WidgetTester tester, NetCall call) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CallDetailScreen(call: call, inspector: inspector),
        ),
      );
    }

    testWidgets('request: headers and body are on one scrolling page', (
      tester,
    ) async {
      await openDetail(tester, _call('/x', status: 200));
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();

      final headers = find.text('Request Headers');
      final body = find.text('Request Body');
      expect(headers, findsOneWidget);
      expect(body, findsOneWidget);

      final headerList = find.ancestor(
        of: headers,
        matching: find.byType(ListView),
      );
      final bodyList = find.ancestor(of: body, matching: find.byType(ListView));
      expect(
        tester.widget(headerList.first),
        same(tester.widget(bodyList.first)),
      );
      // No list or scroll view nested inside the page's list.
      expect(
        find.descendant(
          of: headerList.first,
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: headerList.first, matching: find.byType(ListView)),
        findsNothing,
      );
    });

    testWidgets('response: long headers scroll down to the body', (
      tester,
    ) async {
      final headers = {for (var i = 0; i < 40; i++) 'x-header-$i': 'value-$i'};
      await openDetail(
        tester,
        _call(
          '/x',
          status: 200,
          responseHeaders: headers,
          responseBody: '{"hello":"world"}',
        ),
      );
      await tester.tap(find.text('Response'));
      await tester.pumpAndSettle();

      expect(find.text('Response Headers'), findsOneWidget);
      expect(find.text('40'), findsOneWidget); // header count badge
      expect(find.text('"hello"'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Response Body'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView).hitTestable().first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Response Body'), findsOneWidget);
      expect(find.text('JSON'), findsOneWidget);
    });

    testWidgets('a call without a body says so', (tester) async {
      await openDetail(tester, _call('/x', status: 200));
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();
      expect(find.text('No body'), findsOneWidget);
    });
  });
}
