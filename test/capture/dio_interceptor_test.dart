import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  late HttpServer server;
  late NetInspector inspector;
  late Dio dioClient;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    inspector = NetInspector();
    dioClient = Dio(
      BaseOptions(
        baseUrl: 'http://${server.address.host}:${server.port}',
        connectTimeout: const Duration(seconds: 2),
        receiveTimeout: const Duration(seconds: 2),
      ),
    );
    dioClient.interceptors.add(inspector.dioInterceptor());
  });

  tearDown(() async {
    await server.close(force: true);
  });

  group('NetInspectorDioInterceptor', () {
    test('captures successful GET request and response', () async {
      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'message': 'hello from dio'}));
        unawaited(req.response.close());
      });

      final response = await dioClient.get<Map<String, dynamic>>('/test');
      expect(response.statusCode, 200);

      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;

      expect(call.isDone, isTrue);
      expect(call.request.method, 'GET');
      expect(call.request.uri.path, '/test');
      expect(call.response?.statusCode, 200);
      expect(call.response?.body, isNotNull);

      final decoded = utf8.decode(call.response!.body!);
      expect(decoded, contains('hello from dio'));
    });

    test('captures POST request with JSON body', () async {
      server.listen((req) async {
        final bodyStr = await utf8.decodeStream(req);
        req.response
          ..statusCode = HttpStatus.created
          ..headers.contentType = ContentType.json
          ..write(bodyStr);
        unawaited(req.response.close());
      });

      final response = await dioClient.post<Map<String, dynamic>>(
        '/users',
        data: {'name': 'Ritik', 'role': 'Developer'},
      );

      expect(response.statusCode, 201);
      expect(inspector.currentCalls, hasLength(1));

      final call = inspector.currentCalls.first;
      expect(call.request.method, 'POST');
      expect(call.request.body, isNotNull);

      final reqBody = utf8.decode(call.request.body!);
      expect(reqBody, contains('Ritik'));
    });

    test('captures error response (404 Not Found)', () async {
      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.notFound
          ..write('Resource not found');
        unawaited(req.response.close());
      });

      try {
        await dioClient.get<dynamic>('/not-found');
      } on DioException catch (_) {
        // Expected dio error for 404
      }

      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;

      expect(call.isDone, isTrue);
      expect(call.response?.statusCode, 404);
      expect(call.error, isNotNull);
    });

    test('captures Dio request cancellation', () async {
      server.listen((req) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        req.response.statusCode = 200;
        await req.response.close();
      });

      final cancelToken = CancelToken();

      Future<void>.delayed(const Duration(milliseconds: 50), () {
        cancelToken.cancel('User cancelled request');
      });

      try {
        await dioClient.get<dynamic>('/delayed', cancelToken: cancelToken);
      } on DioException catch (e) {
        expect(e.type, DioExceptionType.cancel);
      }

      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;

      expect(call.isFailed, isTrue);
      expect(call.error?.message, contains('cancel'));
    });

    test('handles Dio ResponseType.bytes', () async {
      final binaryData = [0x01, 0x02, 0x03, 0x04];
      server.listen((req) {
        req.response
          ..statusCode = 200
          ..add(binaryData);
        unawaited(req.response.close());
      });

      final response = await dioClient.get<List<int>>(
        '/bytes',
        options: Options(responseType: ResponseType.bytes),
      );

      expect(response.data, binaryData);
      expect(inspector.currentCalls, hasLength(1));
      final call = inspector.currentCalls.first;
      expect(call.response?.body, binaryData);
    });

    test(
      'caps response body to maxBodyBytes without breaking app payload',
      () async {
        final customInspector = NetInspector(
          config: const InspectorConfig(maxBodyBytes: 10),
        );
        final customDio = Dio(
          BaseOptions(baseUrl: 'http://${server.address.host}:${server.port}'),
        );
        customDio.interceptors.add(customInspector.dioInterceptor());

        final largePayload = 'A' * 100;
        server.listen((req) {
          req.response
            ..statusCode = HttpStatus.ok
            ..write(largePayload);
          unawaited(req.response.close());
        });

        final response = await customDio.get<String>('/large');
        expect(response.data, largePayload);

        final call = customInspector.currentCalls.first;
        expect(call.response?.body?.length, 10);
        expect(call.response?.size, 100);
      },
    );

    test('applies MockResponseRule and returns stubbed response', () async {
      const mockRule = MockResponseRule(
        urlPattern: '/mock-me',
        response: NetResponse(
          statusCode: 200,
          body: [104, 101, 108, 108, 111], // "hello"
        ),
      );
      inspector.addMockRule(mockRule);

      final response = await dioClient.get<dynamic>('/mock-me');
      expect(response.statusCode, 200);
      expect(response.data, 'hello');
    });
  });
}
