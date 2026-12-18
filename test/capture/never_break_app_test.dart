import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:net_inspector/net_inspector.dart';
import 'package:net_inspector/net_inspector_io.dart';

/// A store whose every operation fails, to prove the app never notices.
class _ExplodingStore extends CallStore {
  @override
  void add(NetCall call) => throw StateError('add exploded');

  @override
  void update(NetCall call) => throw StateError('update exploded');

  @override
  void clear() => throw StateError('clear exploded');
}

class _ExplodingSettingsStore extends SettingsStore {
  @override
  Future<InspectorSettings> load() async => throw StateError('load exploded');

  @override
  Future<bool> save(InspectorSettings settings) async =>
      throw StateError('save exploded');
}

void main() {
  late HttpServer server;
  late NetInspector inspector;
  late List<Object> internalErrors;

  setUp(() async {
    internalErrors = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path == '/fail') {
        req.response.statusCode = 500;
      }
      final body = await utf8.decodeStream(req);
      req.response.write('echo:$body');
      unawaited(req.response.close());
    });
    inspector = NetInspector(
      callStore: _ExplodingStore(),
      settingsStore: _ExplodingSettingsStore(),
      onInternalError: (e, _) => internalErrors.add(e),
    );
  });

  tearDown(() async {
    await server.close(force: true);
  });

  String url(String path) =>
      'http://${server.address.host}:${server.port}$path';

  test(
    'Dio: request and response are untouched when the store throws',
    () async {
      final dio = Dio()..interceptors.add(inspector.dioInterceptor());
      final res = await dio.post<String>(url('/x'), data: 'hi');
      expect(res.data, 'echo:hi');
      expect(internalErrors, isNotEmpty);
    },
  );

  test('Dio: the app still sees its own HTTP error', () async {
    final dio = Dio()..interceptors.add(inspector.dioInterceptor());
    await expectLater(
      dio.get<String>(url('/fail')),
      throwsA(
        isA<DioException>().having((e) => e.response?.statusCode, 'code', 500),
      ),
    );
  });

  test('Dio: a malformed start-time extra does not break the call', () async {
    final dio = Dio()..interceptors.add(inspector.dioInterceptor());
    final res = await dio.get<String>(
      url('/x'),
      options: Options(extra: {'_net_inspector_start_time': 'not a date'}),
    );
    expect(res.statusCode, 200);
  });

  test('package:http: response is untouched when the store throws', () async {
    final client = inspector.httpClient();
    final res = await client.post(Uri.parse(url('/x')), body: 'hi');
    expect(res.statusCode, 200);
    expect(res.body, 'echo:hi');
    expect(internalErrors, isNotEmpty);
    client.close();
  });

  test('package:http: the app still gets its own network error', () async {
    final client = inspector.httpClient();
    await expectLater(
      client.get(Uri.parse('http://127.0.0.1:1/nothing')),
      throwsA(isA<http.ClientException>()),
    );
    client.close();
  });

  test(
    'dart:io capture: response is untouched when the store throws',
    () async {
      final capturing = NetInspector(
        callStore: _ExplodingStore(),
        onInternalError: (e, _) => internalErrors.add(e),
      );
      final client = CapturingHttpClient(capturing, HttpClient());
      final req = await client.postUrl(Uri.parse(url('/x')));
      req.write('hi');
      final res = await req.close();
      final body = await utf8.decodeStream(res);
      expect(res.statusCode, 200);
      expect(body, 'echo:hi');
      expect(internalErrors, isNotEmpty);
      client.close();
    },
  );

  test('NetInspector methods swallow store and settings failures', () async {
    final call = NetCall(
      id: '1',
      requestTime: DateTime.now(),
      request: NetRequest(method: 'GET', uri: Uri.parse('http://a.test')),
      state: NetCallState.pending,
    );
    inspector
      ..addCall(call)
      ..updateCall(call)
      ..clear();
    await inspector.initSettings();
    await inspector.updateSettings(const InspectorSettings());
    expect(internalErrors.length, greaterThanOrEqualTo(5));
  });

  test('a throwing onInternalError callback is itself swallowed', () {
    final bad = NetInspector(
      callStore: _ExplodingStore(),
      onInternalError: (_, _) => throw StateError('callback exploded'),
    );
    expect(
      () => bad.addCall(
        NetCall(
          id: '1',
          requestTime: DateTime.now(),
          request: NetRequest(method: 'GET', uri: Uri.parse('http://a.test')),
          state: NetCallState.pending,
        ),
      ),
      returnsNormally,
    );
  });
}
