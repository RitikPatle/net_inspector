import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('v0.2 Features (GraphQL & Mocking & Replay)', () {
    test('detects GraphQL operationName from request body JSON', () {
      final bodyBytes = utf8.encode(
        jsonEncode({
          'operationName': 'GetUserData',
          'query': 'query GetUserData { user { id } }',
        }),
      );

      final opName = NetRequest.detectGraphQLOperation(bodyBytes);
      expect(opName, 'GetUserData');

      final req = NetRequest(
        method: 'POST',
        uri: Uri.parse('https://example.com/graphql'),
        body: bodyBytes,
        graphqlOperationName: opName,
      );

      expect(req.isGraphQL, isTrue);
      expect(req.graphqlOperationName, 'GetUserData');
    });

    test('detects GraphQL operation name from query string syntax', () {
      final bodyBytes = utf8.encode(
        jsonEncode({'query': 'mutation UpdateProfile { updateUser { id } }'}),
      );

      final opName = NetRequest.detectGraphQLOperation(bodyBytes);
      expect(opName, 'UpdateProfile');
    });

    test('MockResponseRule matches string and RegExp patterns', () {
      const ruleString = MockResponseRule(
        urlPattern: '/api/v1/users',
        response: NetResponse(statusCode: 200),
      );

      final ruleRegExp = MockResponseRule(
        urlPattern: RegExp(r'https://.*\.example\.com/.*'),
        response: const NetResponse(statusCode: 200),
      );

      expect(
        ruleString.matches(Uri.parse('https://site.com/api/v1/users')),
        isTrue,
      );
      expect(
        ruleString.matches(Uri.parse('https://site.com/api/v2/users')),
        isFalse,
      );

      expect(
        ruleRegExp.matches(Uri.parse('https://api.example.com/test')),
        isTrue,
      );
      expect(ruleRegExp.matches(Uri.parse('https://other.com/test')), isFalse);
    });

    test('CallReplayer resends captured request', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..write('replayed ok')
          ..close();
      });

      final inspector = NetInspector();
      final originalReq = NetRequest(
        method: 'GET',
        uri: Uri.parse('http://${server.address.host}:${server.port}/test'),
      );
      final originalCall = NetCall(
        id: '1',
        requestTime: DateTime.now(),
        request: originalReq,
      );

      final response = await CallReplayer.replay(
        originalCall,
        inspector: inspector,
      );

      expect(response.statusCode, 200);
      expect(inspector.currentCalls, hasLength(1));

      await server.close(force: true);
    });
  });
}
