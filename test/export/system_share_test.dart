import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/src/export/system_share.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SystemShare', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('returns shared when platform channel handles Share.invoke', () async {
      String? receivedText;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (
        MethodCall call,
      ) async {
        if (call.method == 'Share.invoke') {
          receivedText = call.arguments as String?;
          return null;
        }
        return null;
      });

      final outcome = await SystemShare.shareText('Hello Share');
      expect(outcome, ShareOutcome.shared);
      expect(receivedText, 'Hello Share');
    });

    test(
      'falls back to clipboard when Share.invoke throws PlatformException',
      () async {
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'Share.invoke') {
            throw PlatformException(code: 'UNAVAILABLE');
          }
          return null;
        });

        final outcome = await SystemShare.shareText('Fallback Text');
        expect(outcome, ShareOutcome.copied);
      },
    );
  });
}
