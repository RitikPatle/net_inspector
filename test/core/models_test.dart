import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('NetRequest', () {
    test('creates and copies with correct fields', () {
      final req = NetRequest(
        method: 'POST',
        uri: Uri.parse('https://example.com/api'),
        headers: const {'content-type': 'application/json'},
        body: const [1, 2, 3],
        size: 3,
        graphqlOperationName: 'GetUser',
      );

      expect(req.method, 'POST');
      expect(req.uri.toString(), 'https://example.com/api');
      expect(req.headers['content-type'], 'application/json');
      expect(req.body, const [1, 2, 3]);
      expect(req.size, 3);
      expect(req.isGraphQL, isTrue);
      expect(req.graphqlOperationName, 'GetUser');

      final copy = req.copyWith(method: 'PUT', size: 10);
      expect(copy.method, 'PUT');
      expect(copy.uri, req.uri);
      expect(copy.size, 10);
      expect(copy.body, req.body);
    });

    test('equality and hashCode', () {
      final req1 = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://example.com'),
        headers: const {'a': '1'},
        body: const [10],
      );
      final req2 = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://example.com'),
        headers: const {'a': '1'},
        body: const [10],
      );

      expect(req1, req2);
      expect(req1.hashCode, req2.hashCode);
    });
  });

  group('NetResponse', () {
    test('status code helpers', () {
      const r200 = NetResponse(statusCode: 200);
      const r302 = NetResponse(statusCode: 302);
      const r404 = NetResponse(statusCode: 404);
      const r500 = NetResponse(statusCode: 500);

      expect(r200.isSuccess, isTrue);
      expect(r200.isRedirect, isFalse);
      expect(r302.isRedirect, isTrue);
      expect(r404.isClientError, isTrue);
      expect(r500.isServerError, isTrue);
    });

    test('copyWith and equality', () {
      const resp1 = NetResponse(
        statusCode: 200,
        statusMessage: 'OK',
        headers: {'h': 'v'},
        body: [1, 2],
        size: 2,
      );
      const resp2 = NetResponse(
        statusCode: 200,
        statusMessage: 'OK',
        headers: {'h': 'v'},
        body: [1, 2],
        size: 2,
      );

      expect(resp1, resp2);
      expect(resp1.hashCode, resp2.hashCode);

      final copy = resp1.copyWith(statusCode: 201);
      expect(copy.statusCode, 201);
      expect(copy.statusMessage, 'OK');
      expect(copy.body, resp1.body);
    });
  });

  group('NetError', () {
    test('creates and compares equality', () {
      const err1 = NetError(
        message: 'Timeout',
        error: 'SocketException',
        stackTrace: StackTrace.empty,
      );
      const err2 = NetError(
        message: 'Timeout',
        error: 'SocketException',
        stackTrace: StackTrace.empty,
      );

      expect(err1, err2);
      expect(err1.hashCode, err2.hashCode);

      final copy = err1.copyWith(message: 'Cancelled');
      expect(copy.message, 'Cancelled');
      expect(copy.error, 'SocketException');
      expect(copy.stackTrace, StackTrace.empty);
    });
  });

  group('NetCall', () {
    final sampleReq = NetRequest(
      method: 'GET',
      uri: Uri.parse('https://api.example.com'),
    );
    final startTime = DateTime(2026, 1, 1, 12, 0, 0);

    test('initial state is pending', () {
      final call = NetCall(id: '1', requestTime: startTime, request: sampleReq);

      expect(call.isPending, isTrue);
      expect(call.isDone, isFalse);
      expect(call.isFailed, isFalse);
      expect(call.response, isNull);
      expect(call.error, isNull);
    });

    test('markCompleted transitions to done', () {
      final call = NetCall(id: '1', requestTime: startTime, request: sampleReq);
      const resp = NetResponse(statusCode: 200);

      final doneCall = call.markCompleted(
        resp,
        duration: const Duration(milliseconds: 150),
      );

      expect(doneCall.isDone, isTrue);
      expect(doneCall.response, resp);
      expect(doneCall.duration, const Duration(milliseconds: 150));
    });

    test('markFailed transitions to failed', () {
      final call = NetCall(id: '1', requestTime: startTime, request: sampleReq);
      const err = NetError(message: 'Connection failed');

      final failedCall = call.markFailed(
        err,
        duration: const Duration(milliseconds: 50),
      );

      expect(failedCall.isFailed, isTrue);
      expect(failedCall.error, err);
      expect(failedCall.duration, const Duration(milliseconds: 50));
    });

    test('copyWith and equality', () {
      final call1 = NetCall(
        id: '1',
        requestTime: startTime,
        request: sampleReq,
        duration: const Duration(milliseconds: 100),
      );
      final call2 = NetCall(
        id: '1',
        requestTime: startTime,
        request: sampleReq,
        duration: const Duration(milliseconds: 100),
      );

      expect(call1, call2);
      expect(call1.hashCode, call2.hashCode);

      final copy = call1.copyWith(id: '2');
      expect(copy.id, '2');
      expect(copy.request, sampleReq);
    });
  });
}
