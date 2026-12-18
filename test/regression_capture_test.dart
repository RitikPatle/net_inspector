// Regression tests (network, mock rules, verify CLI) for the fixes verified
// in the 2026-12-17 audit passes (tracker items G-03, G-03b, G-04, G-05,
// G-18, G-18b, G-26). Kept apart from the widget tests: `testWidgets`
// installs a test binding whose fake HttpClient answers every request with 400.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

const _testConfig = InspectorConfig(shakeToOpen: false, persistSettings: false);

void main() {
  group('Capture against a local server (G-04, G-05)', () {
    late HttpServer server;
    late List<String?> receivedMarkers;
    late Uri baseUri;

    setUp(() async {
      receivedMarkers = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUri = Uri.parse('http://${server.address.host}:${server.port}');
      server.listen((req) async {
        receivedMarkers.add(req.headers.value(NetInspectorDedupe.markerHeader));
        await req.drain<void>();
        req.response
          ..statusCode = HttpStatus.ok
          ..write('A' * 100);
        await req.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    for (final hookInstalled in [false, true]) {
      test(
        'server never sees the marker header (global hook: $hookInstalled)',
        () async {
          final inspector = NetInspector(config: _testConfig);
          if (hookInstalled) inspector.captureAllHttp();
          addTearDown(inspector.stopCapturingAllHttp);

          final dio = Dio(BaseOptions(baseUrl: baseUri.toString()));
          dio.interceptors.add(inspector.dioInterceptor());
          await dio.get<String>('/dio');

          final client = inspector.httpClient();
          await client.get(baseUri.resolve('/http'));
          client.close();

          expect(receivedMarkers, [null, null]);
          expect(inspector.currentCalls, hasLength(2));
        },
      );
    }

    test('http wrapper caps the stored body but not the app payload', () async {
      final inspector = NetInspector(
        config: _testConfig.copyWith(maxBodyBytes: 10),
      );
      final client = inspector.httpClient();
      final res = await client.get(baseUri.resolve('/large'));
      client.close();

      expect(res.body, 'A' * 100);
      final call = inspector.currentCalls.single;
      expect(call.response?.body, hasLength(10));
      expect(call.response?.size, 100);
    });

    test('dart:io hook caps the stored body but not the app payload', () async {
      final inspector = NetInspector(
        config: _testConfig.copyWith(maxBodyBytes: 10),
      );
      inspector.captureAllHttp();
      addTearDown(inspector.stopCapturingAllHttp);

      final client = HttpClient();
      final req = await client.getUrl(baseUri.resolve('/large'));
      final res = await req.close();
      final body = await utf8.decodeStream(res);
      client.close();

      expect(body, 'A' * 100);
      final call = inspector.currentCalls.single;
      expect(call.response?.body, hasLength(10));
      expect(call.response?.size, 100);
    });
  });

  group('Mock rules (G-03, G-03b)', () {
    // Port 9 (discard) is never contacted: every request here is mocked.
    final unreachable = Uri.parse('http://127.0.0.1:9');

    NetInspector inspectorWithMock(String body, {Duration? delay}) {
      return NetInspector(config: _testConfig)..addMockRule(
        MockResponseRule(
          urlPattern: '/mock',
          delay: delay,
          response: NetResponse(
            statusCode: 200,
            headers: const {
              'content-type': 'application/json',
              'x-mock': 'yes',
            },
            body: utf8.encode(body),
          ),
        ),
      );
    }

    Dio dioFor(NetInspector inspector) {
      return Dio(BaseOptions(baseUrl: unreachable.toString()))
        ..interceptors.add(inspector.dioInterceptor());
    }

    test(
      'Dio JSON mock works for typed Map requests and passes headers',
      () async {
        final inspector = inspectorWithMock('{"a":1}');
        final res = await dioFor(inspector).get<Map<String, dynamic>>('/mock');
        expect(res.data, {'a': 1});
        expect(res.headers.value('x-mock'), 'yes');
        expect(inspector.currentCalls, hasLength(1));
      },
    );

    test(
      'Dio plain mock returns a String even when the body looks like JSON',
      () async {
        final inspector = inspectorWithMock('{"a":1}');
        final res = await dioFor(inspector).get<String>(
          '/mock',
          options: Options(responseType: ResponseType.plain),
        );
        expect(res.data, '{"a":1}');
      },
    );

    test('Dio bytes mock returns bytes', () async {
      final inspector = inspectorWithMock('{"a":1}');
      final res = await dioFor(inspector).get<List<int>>(
        '/mock',
        options: Options(responseType: ResponseType.bytes),
      );
      expect(utf8.decode(res.data!), '{"a":1}');
    });

    test('Dio stream mock returns a readable ResponseBody', () async {
      final inspector = inspectorWithMock('streamed');
      final res = await dioFor(inspector).get<ResponseBody>(
        '/mock',
        options: Options(responseType: ResponseType.stream),
      );
      final text = await utf8.decodeStream(res.data!.stream);
      expect(text, 'streamed');
    });

    test(
      'http mock returns the stub, records the call and applies the delay',
      () async {
        final inspector = inspectorWithMock(
          'hello',
          delay: const Duration(milliseconds: 50),
        );
        final client = inspector.httpClient();
        final stopwatch = Stopwatch()..start();
        final res = await client.get(unreachable.resolve('/mock'));
        stopwatch.stop();
        client.close();

        expect(res.statusCode, 200);
        expect(res.body, 'hello');
        expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(50));
        expect(inspector.currentCalls, hasLength(1));
        expect(inspector.currentCalls.single.response?.statusCode, 200);
      },
    );
  });

  group('verify CLI (G-18, G-18b)', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('net_inspector_verify_');
    });
    tearDown(() => dir.delete(recursive: true));

    int runVerify(String source) {
      File('${dir.path}/a.dart').writeAsStringSync(source);
      return Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        dir.path,
      ]).exitCode;
    }

    test('ignores comments that mention the package', () {
      expect(
        runVerify(
          '// see package:net_inspector/net_inspector.dart\n'
          "/// 'package:net_inspector/net_inspector.dart'\n"
          "/* import 'package:net_inspector/net_inspector.dart';\n*/\n"
          'void main() {}\n',
        ),
        0,
      );
    });

    test('does not flag packages whose name starts with net_inspector', () {
      expect(
        runVerify("import 'package:net_inspector_example/app.dart';\n"),
        0,
      );
    });

    test('flags conditional imports split over two lines', () {
      expect(
        runVerify(
          "import 'stub.dart'\n"
          "    if (dart.library.io) 'package:net_inspector/net_inspector.dart';\n",
        ),
        1,
      );
    });
  });
}
