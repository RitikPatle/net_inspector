import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  late HttpServer server;
  late NetInspector inspector;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    inspector = NetInspector();
    inspector.captureAllHttp();
  });

  tearDown(() async {
    inspector.stopCapturingAllHttp();
    await server.close(force: true);
  });

  group('CapturingHttpOverrides & Global Hook', () {
    test('captures direct dart:io HttpClient traffic', () async {
      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..write('dart:io response')
          ..close();
      });

      final client = HttpClient();
      final req = await client.getUrl(
        Uri.parse('http://${server.address.host}:${server.port}/dart-io'),
      );
      final res = await req.close();
      final body = await utf8.decodeStream(res);

      expect(res.statusCode, 200);
      expect(body, 'dart:io response');

      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;

      expect(call.request.method, 'GET');
      expect(call.response?.statusCode, 200);
      expect(utf8.decode(call.response!.body!), 'dart:io response');
    });

    test(
      'prevents duplicate recording when Dio interceptor is also used',
      () async {
        var serverReceivedMarkerHeader = false;

        server.listen((req) {
          serverReceivedMarkerHeader =
              req.headers.value(NetInspectorDedupe.markerHeader) != null;
          req.response
            ..statusCode = HttpStatus.ok
            ..write('dio with global hook')
            ..close();
        });

        final dio = Dio(
          BaseOptions(baseUrl: 'http://${server.address.host}:${server.port}'),
        );
        dio.interceptors.add(inspector.dioInterceptor());

        final response = await dio.get<String>('/dedupe');

        expect(response.statusCode, 200);
        expect(inspector.currentCalls, hasLength(1));
        expect(serverReceivedMarkerHeader, isFalse);
      },
    );

    test(
      'prevents duplicate recording when package:http client is also used',
      () async {
        var serverReceivedMarkerHeader = false;

        server.listen((req) {
          serverReceivedMarkerHeader =
              req.headers.value(NetInspectorDedupe.markerHeader) != null;
          req.response
            ..statusCode = HttpStatus.ok
            ..write('http client with global hook')
            ..close();
        });

        final client = inspector.httpClient();
        final res = await client.get(
          Uri.parse('http://${server.address.host}:${server.port}/dedupe-http'),
        );

        expect(res.statusCode, 200);
        expect(inspector.currentCalls, hasLength(1));
        expect(serverReceivedMarkerHeader, isFalse);

        client.close();
      },
    );
  });
}
