import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('Redactor.redactHeaders', () {
    const sensitive = {'authorization', 'x-api-key'};
    final headers = {
      'Authorization': 'Bearer secret_token',
      'X-API-KEY': 'key123',
      'Content-Type': 'application/json',
    };

    test('returns empty map when HeaderVisibility.hide', () {
      final redacted = Redactor.redactHeaders(
        headers: headers,
        visibility: HeaderVisibility.hide,
        sensitiveHeaders: sensitive,
      );
      expect(redacted, isEmpty);
    });

    test('returns unmasked headers when HeaderVisibility.show', () {
      final redacted = Redactor.redactHeaders(
        headers: headers,
        visibility: HeaderVisibility.show,
        sensitiveHeaders: sensitive,
      );
      expect(redacted['Authorization'], 'Bearer secret_token');
      expect(redacted['X-API-KEY'], 'key123');
      expect(redacted['Content-Type'], 'application/json');
    });

    test('masks sensitive headers when HeaderVisibility.mask', () {
      final redacted = Redactor.redactHeaders(
        headers: headers,
        visibility: HeaderVisibility.mask,
        sensitiveHeaders: sensitive,
      );
      expect(redacted['Authorization'], InspectorConfig.mask);
      expect(redacted['X-API-KEY'], InspectorConfig.mask);
      expect(redacted['Content-Type'], 'application/json');
    });
  });

  group('Redactor.redactJson', () {
    const redactKeys = {'password', 'token'};

    test('recursively masks matching keys in maps and lists', () {
      final input = {
        'user': {'name': 'Ritik', 'PASSWORD': 'supersecretpassword'},
        'tokens': [
          {'Token': 'abc123token'},
          {'public_id': 42},
        ],
      };

      final result =
          Redactor.redactJson(input, redactKeys) as Map<String, dynamic>;
      final user = result['user'] as Map<String, dynamic>;
      final tokens = result['tokens'] as List<dynamic>;

      expect(user['name'], 'Ritik');
      expect(user['PASSWORD'], InspectorConfig.mask);

      final token0 = tokens[0] as Map<String, dynamic>;
      expect(token0['Token'], InspectorConfig.mask);

      final token1 = tokens[1] as Map<String, dynamic>;
      expect(token1['public_id'], 42);
    });
  });

  group('Redactor.redactBody', () {
    const redactKeys = {'password', 'access_token'};

    test('redacts JSON body bytes', () {
      final bodyStr = jsonEncode({
        'username': 'john',
        'password': 'my-password',
      });
      final bytes = utf8.encode(bodyStr);

      final redactedBytes = Redactor.redactBody(
        bodyBytes: bytes,
        redactKeys: redactKeys,
      );
      expect(redactedBytes, isNotNull);

      final redactedJson =
          jsonDecode(utf8.decode(redactedBytes!)) as Map<String, dynamic>;
      expect(redactedJson['username'], 'john');
      expect(redactedJson['password'], InspectorConfig.mask);
    });

    test('leaves non-JSON body bytes untouched', () {
      final bytes = [0x01, 0x02, 0x03, 0x04];
      final redacted = Redactor.redactBody(
        bodyBytes: bytes,
        redactKeys: redactKeys,
      );
      expect(redacted, bytes);
    });
  });
}
