import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models/net_call.dart';
import '../core/models/net_error.dart';
import '../core/models/net_request.dart';
import '../core/models/net_response.dart';
import '../core/safety.dart';
import '../net_inspector.dart';
import 'dedupe.dart';
import 'http_overrides_capture.dart';

/// An [http.BaseClient] wrapper that captures network traffic for [NetInspector].
class NetInspectorHttpClient extends http.BaseClient {
  /// Creates an `http.Client` wrapper around [inner] (defaults to [http.Client]).
  NetInspectorHttpClient(this.inspector, [http.Client? inner])
    : _inner = inner ?? http.Client();

  /// The inspector instance receiving captured calls.
  final NetInspector inspector;

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!inspector.isCapturing) {
      return _inner.send(request);
    }

    final startTime = DateTime.now();

    // Recording is best effort: if it fails, the request is sent untouched.
    http.StreamedResponse? mocked;
    try {
      mocked = await _findMock(request, startTime);
    } catch (error, stackTrace) {
      reportInternalError(inspector, 'http.mock', error, stackTrace);
    }
    if (mocked != null) return mocked;

    final call = runSafely(
      inspector,
      'http.recordRequest',
      () => _recordRequest(request, startTime),
    );

    final http.StreamedResponse response;
    try {
      response = await _inner.send(request);
    } catch (error, stackTrace) {
      // A real network error: record it, then let the app see it unchanged.
      if (call != null) {
        runSafely(inspector, 'http.recordError', () {
          inspector.updateCall(
            call.markFailed(
              NetError(
                message: error.toString(),
                error: error,
                stackTrace: stackTrace,
              ),
              duration: DateTime.now().difference(startTime),
            ),
          );
        });
      }
      rethrow;
    }

    if (call == null) return response;
    return runSafely(
          inspector,
          'http.wrapResponse',
          () => _wrapResponse(response, call, startTime),
        ) ??
        response;
  }

  Future<http.StreamedResponse?> _findMock(
    http.BaseRequest request,
    DateTime startTime,
  ) async {
    for (final rule in inspector.mockRules) {
      if (!rule.matches(request.url)) continue;
      if (rule.delay != null) {
        await Future<void>.delayed(rule.delay!);
      }
      final mock = rule.response;
      if (mock == null) continue;

      final bodyBytes = mock.body ?? [];
      inspector.addCall(
        NetCall(
          id: NetInspectorDedupe.generateId(),
          requestTime: startTime,
          request: NetRequest(
            method: request.method,
            uri: request.url,
            headers: Map<String, String>.from(request.headers),
            size: request.contentLength,
          ),
          response: mock,
          duration: DateTime.now().difference(startTime),
          state: NetCallState.done,
        ),
      );

      return http.StreamedResponse(
        Stream.value(bodyBytes),
        mock.statusCode,
        contentLength: mock.size ?? bodyBytes.length,
        headers: mock.headers,
        reasonPhrase: mock.statusMessage,
        request: request,
      );
    }
    return null;
  }

  NetCall _recordRequest(http.BaseRequest request, DateTime startTime) {
    final id = NetInspectorDedupe.generateId();
    if (CapturingHttpOverrides.isInstalled) {
      try {
        request.headers[NetInspectorDedupe.markerHeader] = id;
      } catch (_) {
        // Ignore if request headers map is unmodifiable
      }
    }

    List<int>? requestBodyBytes;
    if (request is http.Request) {
      requestBodyBytes = request.bodyBytes;
    } else if (request is http.MultipartRequest) {
      final fields = request.fields.entries
          .map((e) => '${e.key}=${e.value}')
          .join('&');
      final files = request.files
          .map((f) => '${f.field}=filename:${f.filename}')
          .join('&');
      requestBodyBytes = utf8.encode(
        [fields, files].where((s) => s.isNotEmpty).join('&'),
      );
    }

    final maxBytes = inspector.config.maxBodyBytes;
    List<int>? cappedReqBody;
    if (requestBodyBytes != null) {
      cappedReqBody = requestBodyBytes.length > maxBytes
          ? requestBodyBytes.sublist(0, maxBytes)
          : requestBodyBytes;
    }

    final call = NetCall(
      id: id,
      requestTime: startTime,
      request: NetRequest(
        method: request.method,
        uri: request.url,
        headers: Map<String, String>.from(request.headers),
        body: cappedReqBody,
        size: requestBodyBytes?.length ?? request.contentLength,
        graphqlOperationName: NetRequest.detectGraphQLOperation(
          requestBodyBytes,
        ),
      ),
      state: NetCallState.pending,
    );
    inspector.addCall(call);
    return call;
  }

  /// Returns a response whose body stream is the original stream, with a copy
  /// of the first bytes recorded on the side. Pause, resume and cancel by the
  /// app are passed on to the original stream.
  http.StreamedResponse _wrapResponse(
    http.StreamedResponse response,
    NetCall call,
    DateTime startTime,
  ) {
    final maxBytes = inspector.config.maxBodyBytes;
    final responseBytes = <int>[];
    var totalSize = 0;
    StreamSubscription<List<int>>? source;
    late final StreamController<List<int>> out;

    out = StreamController<List<int>>(
      onListen: () {
        source = response.stream.listen(
          (chunk) {
            runSafely(inspector, 'http.recordChunk', () {
              totalSize += chunk.length;
              if (responseBytes.length < maxBytes) {
                final cap = maxBytes - responseBytes.length;
                responseBytes.addAll(
                  chunk.length <= cap ? chunk : chunk.sublist(0, cap),
                );
              }
            });
            out.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            runSafely(inspector, 'http.recordStreamError', () {
              inspector.updateCall(
                call.markFailed(
                  NetError(
                    message: error.toString(),
                    error: error,
                    stackTrace: stackTrace,
                  ),
                  duration: DateTime.now().difference(startTime),
                ),
              );
            });
            out.addError(error, stackTrace);
            unawaited(out.close());
          },
          onDone: () {
            runSafely(inspector, 'http.recordResponse', () {
              inspector.updateCall(
                call.markCompleted(
                  NetResponse(
                    statusCode: response.statusCode,
                    statusMessage: response.reasonPhrase,
                    headers: Map<String, String>.from(response.headers),
                    body: responseBytes,
                    size: totalSize > 0 ? totalSize : response.contentLength,
                  ),
                  duration: DateTime.now().difference(startTime),
                ),
              );
            });
            unawaited(out.close());
          },
          cancelOnError: true,
        );
      },
      onPause: () => source?.pause(),
      onResume: () => source?.resume(),
      onCancel: () => source?.cancel(),
    );

    return http.StreamedResponse(
      out.stream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
