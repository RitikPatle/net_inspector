import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:net_inspector/net_inspector.dart';

void main() {
  late HttpServer server;
  late NetInspector inspector;
  late http.Client httpClient;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    inspector = NetInspector();
    httpClient = inspector.httpClient();
  });

  tearDown(() async {
    httpClient.close();
    await server.close(force: true);
  });

  group('NetInspectorHttpClient', () {
    test('captures HTTP GET request', () async {
      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.text
          ..write('hello package:http');
        unawaited(req.response.close());
      });

      final url = Uri.parse(
        'http://${server.address.host}:${server.port}/info',
      );
      final res = await httpClient.get(url);

      expect(res.statusCode, 200);
      expect(res.body, 'hello package:http');

      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;

      expect(call.isDone, isTrue);
      expect(call.request.method, 'GET');
      expect(call.response?.statusCode, 200);
      expect(utf8.decode(call.response!.body!), 'hello package:http');
    });

    test('captures HTTP POST request with body', () async {
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        req.response
          ..statusCode = HttpStatus.created
          ..write('created: $body');
        unawaited(req.response.close());
      });

      final url = Uri.parse(
        'http://${server.address.host}:${server.port}/post',
      );
      final res = await httpClient.post(
        url,
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'item': 'widget'}),
      );

      expect(res.statusCode, 201);
      expect(inspector.currentCalls, hasLength(1));

      final call = inspector.currentCalls.first;
      expect(call.request.method, 'POST');
      expect(utf8.decode(call.request.body!), jsonEncode({'item': 'widget'}));
      expect(utf8.decode(call.response!.body!), 'created: {"item":"widget"}');
    });

    test('captures HTTP MultipartRequest', () async {
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        req.response
          ..statusCode = HttpStatus.ok
          ..write('received ${body.length} bytes');
        unawaited(req.response.close());
      });

      final url = Uri.parse(
        'http://${server.address.host}:${server.port}/upload',
      );
      final req = http.MultipartRequest('POST', url)
        ..fields['name'] = 'Ritik'
        ..files.add(
          http.MultipartFile.fromString(
            'file',
            'file content hello',
            filename: 'test.txt',
          ),
        );

      final streamedRes = await httpClient.send(req);
      final res = await http.Response.fromStream(streamedRes);

      expect(res.statusCode, 200);
      expect(inspector.currentCalls, hasLength(1));

      final call = inspector.currentCalls.first;
      expect(call.request.method, 'POST');
      expect(utf8.decode(call.request.body!), contains('name=Ritik'));
    });
  });
}
