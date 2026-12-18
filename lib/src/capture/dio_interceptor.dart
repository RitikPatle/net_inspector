import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/models/net_call.dart';
import '../core/models/net_error.dart';
import '../core/models/net_request.dart';
import '../core/models/net_response.dart';
import '../core/safety.dart';
import '../net_inspector.dart';
import 'dedupe.dart';
import 'http_overrides_capture.dart';

/// Dio [Interceptor] that captures HTTP traffic for [NetInspector].
class NetInspectorDioInterceptor extends Interceptor {
  /// Creates a Dio interceptor bound to [inspector].
  NetInspectorDioInterceptor(this.inspector);

  /// The inspector instance receiving captured calls.
  final NetInspector inspector;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // The handler is called exactly once, whatever happens while recording:
    // an inspector bug must never stop or fail the app's request.
    Response<dynamic>? mocked;
    try {
      mocked = await _recordRequest(options);
    } catch (error, stackTrace) {
      reportInternalError(inspector, 'dio.onRequest', error, stackTrace);
    }
    if (mocked != null) {
      handler.resolve(mocked);
    } else {
      handler.next(options);
    }
  }

  /// Records [options] and returns a mocked response if a mock rule matches,
  /// or null to let the request go on.
  Future<Response<dynamic>?> _recordRequest(RequestOptions options) async {
    if (!inspector.isCapturing) {
      return null;
    }

    final rawBodyBytes = _extractRequestBody(options.data);

    for (final rule in inspector.mockRules) {
      if (rule.matches(options.uri)) {
        final startTime = DateTime.now();
        if (rule.delay != null) {
          await Future<void>.delayed(rule.delay!);
        }

        final duration = DateTime.now().difference(startTime);

        if (rule.response != null) {
          final mock = rule.response!;
          final resData = _mockResponseData(options, mock);

          final headersMap = <String, String>{};
          options.headers.forEach((key, value) {
            if (value != null) {
              headersMap[key] = value.toString();
            }
          });

          final request = NetRequest(
            method: options.method,
            uri: options.uri,
            headers: headersMap,
            body: rawBodyBytes,
            size: rawBodyBytes?.length ?? 0,
            graphqlOperationName: NetRequest.detectGraphQLOperation(
              rawBodyBytes,
            ),
          );

          final mockCall = NetCall(
            id: NetInspectorDedupe.generateId(),
            requestTime: startTime,
            request: request,
            response: rule.response,
            duration: duration,
            state: NetCallState.done,
          );

          inspector.addCall(mockCall);

          final response = Response<dynamic>(
            requestOptions: options,
            statusCode: mock.statusCode,
            statusMessage: mock.statusMessage,
            headers: Headers.fromMap({
              for (final entry in mock.headers.entries)
                entry.key: [entry.value],
            }),
            data: resData,
          );
          return response;
        }
      }
    }

    final id = NetInspectorDedupe.generateId();
    if (CapturingHttpOverrides.isInstalled) {
      options.headers[NetInspectorDedupe.markerHeader] = id;
    }
    options.extra['_net_inspector_id'] = id;
    options.extra['_net_inspector_start_time'] = DateTime.now();

    final totalSize = rawBodyBytes?.length ?? 0;
    final maxBytes = inspector.config.maxBodyBytes;
    List<int>? cappedBody;
    if (rawBodyBytes != null) {
      cappedBody = rawBodyBytes.length > maxBytes
          ? rawBodyBytes.sublist(0, maxBytes)
          : rawBodyBytes;
    }

    final headersMap = <String, String>{};
    options.headers.forEach((key, value) {
      if (value != null) {
        headersMap[key] = value.toString();
      }
    });

    final request = NetRequest(
      method: options.method,
      uri: options.uri,
      headers: headersMap,
      body: cappedBody,
      size: totalSize,
      graphqlOperationName: NetRequest.detectGraphQLOperation(rawBodyBytes),
    );

    final call = NetCall(
      id: id,
      requestTime: options.extra['_net_inspector_start_time'] as DateTime,
      request: request,
      state: NetCallState.pending,
    );

    inspector.addCall(call);
    return null;
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    runSafely(inspector, 'dio.onResponse', () => _recordResponse(response));
    handler.next(response);
  }

  void _recordResponse(Response<dynamic> response) {
    if (!inspector.isActive) {
      return;
    }

    final id = response.requestOptions.extra['_net_inspector_id'] as String?;
    if (id != null) {
      final startTime =
          response.requestOptions.extra['_net_inspector_start_time']
              as DateTime? ??
          DateTime.now();
      final duration = DateTime.now().difference(startTime);

      final existingCall = inspector.callStore.getById(id);
      if (existingCall != null) {
        final rawBodyBytes = _extractResponseBody(response.data);
        final totalSize = rawBodyBytes?.length ?? 0;
        final maxBytes = inspector.config.maxBodyBytes;
        List<int>? cappedBody;
        if (rawBodyBytes != null) {
          cappedBody = rawBodyBytes.length > maxBytes
              ? rawBodyBytes.sublist(0, maxBytes)
              : rawBodyBytes;
        }

        final headersMap = <String, String>{};
        response.headers.forEach((name, values) {
          headersMap[name] = values.join(', ');
        });

        final netResponse = NetResponse(
          statusCode: response.statusCode ?? 0,
          statusMessage: response.statusMessage,
          headers: headersMap,
          body: cappedBody,
          size: totalSize,
        );

        final updatedCall = existingCall.markCompleted(
          netResponse,
          duration: duration,
        );
        inspector.updateCall(updatedCall);
      }
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    runSafely(inspector, 'dio.onError', () => _recordError(err));
    handler.next(err);
  }

  void _recordError(DioException err) {
    if (!inspector.isActive) {
      return;
    }

    final id = err.requestOptions.extra['_net_inspector_id'] as String?;
    if (id != null) {
      final startTime =
          err.requestOptions.extra['_net_inspector_start_time'] as DateTime? ??
          DateTime.now();
      final duration = DateTime.now().difference(startTime);

      final existingCall = inspector.callStore.getById(id);
      if (existingCall != null) {
        NetResponse? netResponse;
        if (err.response != null) {
          final rawBodyBytes = _extractResponseBody(err.response!.data);
          final totalSize = rawBodyBytes?.length ?? 0;
          final maxBytes = inspector.config.maxBodyBytes;
          List<int>? cappedBody;
          if (rawBodyBytes != null) {
            cappedBody = rawBodyBytes.length > maxBytes
                ? rawBodyBytes.sublist(0, maxBytes)
                : rawBodyBytes;
          }

          final headersMap = <String, String>{};
          err.response!.headers.forEach((name, values) {
            headersMap[name] = values.join(', ');
          });

          netResponse = NetResponse(
            statusCode: err.response!.statusCode ?? 0,
            statusMessage: err.response!.statusMessage,
            headers: headersMap,
            body: cappedBody,
            size: totalSize,
          );
        }

        final netError = NetError(
          message: err.message ?? err.toString(),
          error: err.error,
          stackTrace: err.stackTrace,
        );

        NetCall updatedCall;
        if (netResponse != null) {
          updatedCall = existingCall.copyWith(
            state: NetCallState.done,
            response: netResponse,
            error: netError,
            duration: duration,
          );
        } else {
          updatedCall = existingCall.markFailed(netError, duration: duration);
        }
        inspector.updateCall(updatedCall);
      }
    }
  }

  /// Builds the `data` of a mocked Dio [Response] in the shape the request
  /// asked for, so typed calls such as `dio.get<Map<String, dynamic>>()` or
  /// `dio.get<String>()` receive the type they expect.
  Object? _mockResponseData(RequestOptions options, NetResponse mock) {
    final bytes = mock.body ?? const <int>[];
    switch (options.responseType) {
      case ResponseType.bytes:
        return Uint8List.fromList(bytes);
      case ResponseType.stream:
        return ResponseBody.fromBytes(
          bytes,
          mock.statusCode,
          statusMessage: mock.statusMessage,
          headers: {
            for (final entry in mock.headers.entries) entry.key: [entry.value],
          },
        );
      case ResponseType.plain:
        return mock.body == null
            ? null
            : utf8.decode(bytes, allowMalformed: true);
      case ResponseType.json:
        if (mock.body == null) return null;
        final text = utf8.decode(bytes, allowMalformed: true);
        try {
          return jsonDecode(text);
        } on FormatException {
          return text;
        }
    }
  }

  List<int>? _extractRequestBody(dynamic data) {
    if (data == null) return null;
    if (data is String) return utf8.encode(data);
    if (data is List<int>) return data;
    if (data is Map || data is List) {
      try {
        return utf8.encode(jsonEncode(data));
      } catch (_) {}
    }
    if (data is FormData) {
      final fields = data.fields.map((f) => '${f.key}=${f.value}').join('&');
      final files = data.files
          .map((f) => '${f.key}=filename:${f.value.filename}')
          .join('&');
      return utf8.encode([fields, files].where((s) => s.isNotEmpty).join('&'));
    }
    return null;
  }

  List<int>? _extractResponseBody(dynamic data) {
    if (data == null) return null;
    if (data is String) return utf8.encode(data);
    if (data is List<int>) return data;
    if (data is Map || data is List) {
      try {
        return utf8.encode(jsonEncode(data));
      } catch (_) {}
    }
    return null;
  }
}
