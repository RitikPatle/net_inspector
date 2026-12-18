import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('Exporters & Redaction Rules', () {
    const config = InspectorConfig(
      sensitiveHeaders: {'Authorization'},
      redactBodyKeys: {'password', 'token'},
    );

    final req = NetRequest(
      method: 'POST',
      uri: Uri.parse('https://api.example.com/login'),
      headers: const {
        'Authorization': 'Bearer secret_token',
        'Content-Type': 'application/json',
      },
      body: utf8.encode(
        jsonEncode({'username': 'john', 'password': 'secret_password_123'}),
      ),
    );

    final resp = NetResponse(
      statusCode: 200,
      headers: const {'Set-Cookie': 'session=abc'},
      body: utf8.encode(
        jsonEncode({'status': 'ok', 'token': 'jwt_secret_token'}),
      ),
    );

    final call = NetCall(
      id: 'test_export_1',
      requestTime: DateTime.utc(2026, 1, 1, 12, 0, 0),
      request: req,
    ).markCompleted(resp);

    test('CurlExporter applies redaction by default', () {
      final curl = CurlExporter.export(call, config: config);

      expect(curl, contains("curl -X POST 'https://api.example.com/login'"));
      expect(curl, contains('Authorization: ${InspectorConfig.mask}'));
      expect(curl, contains(InspectorConfig.mask));
      expect(curl, isNot(contains('secret_token')));
      expect(curl, isNot(contains('secret_password_123')));
    });

    test('CurlExporter includes secrets when includeSecrets is true', () {
      final curl = CurlExporter.export(
        call,
        config: config,
        includeSecrets: true,
      );

      expect(curl, contains('Bearer secret_token'));
      expect(curl, contains('secret_password_123'));
    });

    test('HarExporter produces valid HAR 1.2 JSON structure', () {
      final harString = HarExporter.export([call], config: config);
      final jsonMap = jsonDecode(harString) as Map<String, dynamic>;
      final log = jsonMap['log'] as Map<String, dynamic>;

      expect(log, isNotNull);
      expect(log['version'], '1.2');

      final entries = log['entries'] as List<dynamic>;
      expect(entries, hasLength(1));

      final entry = entries.first as Map<String, dynamic>;
      final reqMap = entry['request'] as Map<String, dynamic>;
      expect(reqMap['method'], 'POST');
      expect(reqMap['url'], 'https://api.example.com/login');

      final postData = reqMap['postData'] as Map<String, dynamic>;
      final postText = postData['text'] as String;
      expect(postText, contains(InspectorConfig.mask));
      expect(postText, isNot(contains('secret_password_123')));
    });

    test('TextExporter formats readable summary with redaction', () {
      final text = TextExporter.export(call, config: config);

      expect(text, contains('=== NetInspector Call Log ==='));
      expect(text, contains('Method: POST'));
      expect(text, contains('URL: https://api.example.com/login'));
      expect(text, contains('Authorization: ${InspectorConfig.mask}'));
      expect(text, isNot(contains('secret_token')));
    });
  });
}
