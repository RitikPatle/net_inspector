import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const config = InspectorConfig();

  late List<String> methods;
  String? sharedText;
  String? copiedText;

  void mockPlatform({bool shareThrows = false, bool clipboardThrows = false}) {
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      methods.add(call.method);
      if (call.method == 'Share.invoke') {
        if (shareThrows) throw PlatformException(code: 'nope');
        sharedText = call.arguments as String?;
      } else if (call.method == 'Clipboard.setData') {
        if (clipboardThrows) throw PlatformException(code: 'nope');
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
  }

  setUp(() {
    methods = [];
    sharedText = null;
    copiedText = null;
  });

  tearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );

  group('SystemShare', () {
    test('shares the exact text', () async {
      mockPlatform();
      expect(await SystemShare.shareText('Hello'), ShareOutcome.shared);
      expect(sharedText, 'Hello');
      expect(methods, ['Share.invoke']);
    });

    test('Share.invoke refused: copies', () async {
      mockPlatform(shareThrows: true);
      expect(await SystemShare.shareText('Hello'), ShareOutcome.copied);
      expect(copiedText, 'Hello');
    });

    test('both refused: failed, and nothing is thrown', () async {
      mockPlatform(shareThrows: true, clipboardThrows: true);
      expect(await SystemShare.shareText('Hello'), ShareOutcome.failed);
    });

    test('text over the limit is copied, never shared', () async {
      mockPlatform();
      final big = 'a' * (SystemShare.maxShareChars + 1);
      expect(await SystemShare.shareText(big), ShareOutcome.copied);
      expect(methods, ['Clipboard.setData']);
    });
  });

  group('InspectorShare', () {
    test('cURL, HAR, text and summary share normal-sized exports', () async {
      mockPlatform();
      final call = _call(1);
      expect(
        await InspectorShare.shareCallAsCurl(call, config: config),
        ShareOutcome.shared,
      );
      expect(sharedText, startsWith('curl -X POST'));
      expect(
        await InspectorShare.shareCallsAsHar([call], config: config),
        ShareOutcome.shared,
      );
      expect(sharedText, contains('"version": "1.2"'));
      expect(
        await InspectorShare.shareCallAsText(call, config: config),
        ShareOutcome.shared,
      );
      expect(sharedText, contains('NetInspector Call Log'));
      expect(
        await InspectorShare.shareCallsAsText([call], config: config),
        ShareOutcome.shared,
      );
      expect(sharedText, contains('NetInspector Export (1 calls)'));
    });

    test('subject is accepted and ignored', () async {
      mockPlatform();
      expect(
        await InspectorShare.shareText('hi', subject: 'ignored'),
        ShareOutcome.shared,
      );
      expect(sharedText, 'hi');
    });

    test('a big export is shortened and still shared', () async {
      mockPlatform();
      // 2 bodies of 150k chars: too big as is, small once bodies are cut.
      final call = _call(1, bodyChars: 150000);
      final outcome = await InspectorShare.shareCallsAsHar([
        call,
      ], config: config);
      expect(outcome, ShareOutcome.shared);
      expect(sharedText, contains('[truncated by net_inspector]'));
      expect(sharedText!.length, lessThanOrEqualTo(SystemShare.maxShareChars));
    });

    test(
      'still too big after shortening: copied, reported as too large',
      () async {
        mockPlatform();
        // Bodies under the 2000 cut, but 600 calls add up past the limit.
        final calls = [for (var i = 0; i < 600; i++) _call(i, bodyChars: 1500)];
        final outcome = await InspectorShare.shareCallsAsHar(
          calls,
          config: config,
        );
        expect(outcome, ShareOutcome.copiedTooLarge);
        expect(methods, ['Clipboard.setData']);
        expect(copiedText, isNotNull);
      },
    );

    test(
      'Share refused on a normal export: plain copied, not too large',
      () async {
        mockPlatform(shareThrows: true);
        expect(
          await InspectorShare.shareCallAsCurl(_call(1), config: config),
          ShareOutcome.copied,
        );
      },
    );

    test('exports can be shortened directly', () {
      final call = _call(1, bodyChars: 5000);
      expect(
        CurlExporter.export(call, config: config, maxBodyChars: 100),
        contains('[truncated by net_inspector]'),
      );
      expect(
        TextExporter.exportSummary([call], config: config, maxBodyChars: 100),
        contains('[truncated by net_inspector]'),
      );
      expect(
        CurlExporter.export(call, config: config),
        isNot(contains('truncated')),
      );
    });
  });
}
