import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('InspectorConfig', () {
    test('has safe defaults', () {
      const config = InspectorConfig();
      expect(config.enabled, isTrue);
      expect(config.shakeToOpen, isTrue);
      expect(config.showFloatingBubble, isTrue);
      expect(config.headerVisibility, HeaderVisibility.mask);
      expect(config.maxCalls, 500);
      expect(config.maxBodyBytes, 1024 * 1024);
      expect(config.persistSettings, isTrue);
    });

    test('matches sensitive headers ignoring case', () {
      const config = InspectorConfig();
      expect(config.isSensitiveHeader('Authorization'), isTrue);
      expect(config.isSensitiveHeader('SET-COOKIE'), isTrue);
      expect(config.isSensitiveHeader('content-type'), isFalse);
    });

    test('matches custom sensitive headers ignoring case', () {
      const config = InspectorConfig(sensitiveHeaders: {'X-Tenant-Secret'});
      expect(config.isSensitiveHeader('x-tenant-secret'), isTrue);
      expect(config.isSensitiveHeader('authorization'), isFalse);
    });

    test('matches redacted body keys ignoring case', () {
      const config = InspectorConfig();
      expect(config.isRedactedBodyKey('Password'), isTrue);
      expect(config.isRedactedBodyKey('username'), isFalse);
    });

    test('copyWith replaces only the given fields', () {
      const config = InspectorConfig();
      final updated = config.copyWith(
        shakeToOpen: false,
        headerVisibility: HeaderVisibility.hide,
      );
      expect(updated.shakeToOpen, isFalse);
      expect(updated.headerVisibility, HeaderVisibility.hide);
      expect(updated.showFloatingBubble, config.showFloatingBubble);
      expect(updated.maxCalls, config.maxCalls);
    });

    test('equality and hashCode follow the values', () {
      const a = InspectorConfig(sensitiveHeaders: {'a', 'b'});
      const b = InspectorConfig(sensitiveHeaders: {'b', 'a'});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.copyWith(enabled: false)));
    });
  });
}
