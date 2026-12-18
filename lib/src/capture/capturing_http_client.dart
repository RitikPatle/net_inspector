// ignore_for_file: close_sinks

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/models/net_call.dart';
import '../core/models/net_error.dart';
import '../core/models/net_request.dart';
import '../core/models/net_response.dart';
import '../core/safety.dart';
import '../net_inspector.dart';
import 'dedupe.dart';

/// An [HttpClient] wrapper that intercepts `dart:io` HTTP requests for [NetInspector].
class CapturingHttpClient implements HttpClient {
  /// Creates a capturing wrapper around [inner] for [inspector].
  CapturingHttpClient(this.inspector, [HttpClient? inner])
    : _inner = inner ?? HttpClient();

  /// The inspector instance receiving captured calls.
  final NetInspector inspector;
  final HttpClient _inner;

  @override
  bool get autoUncompress => _inner.autoUncompress;
  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;

  @override
  Duration? get connectionTimeout => _inner.connectionTimeout;
  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;

  @override
  Duration get idleTimeout => _inner.idleTimeout;
  @override
  set idleTimeout(Duration value) => _inner.idleTimeout = value;

  @override
  int? get maxConnectionsPerHost => _inner.maxConnectionsPerHost;
  @override
  set maxConnectionsPerHost(int? value) => _inner.maxConnectionsPerHost = value;

  @override
  String? get userAgent => _inner.userAgent;
  @override
  set userAgent(String? value) => _inner.userAgent = value;

  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(
      Uri url,
      String? proxyHost,
      int? proxyPort,
    )?
    f,
  ) {
    _inner.connectionFactory = f;
  }

  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) {
    _inner.addCredentials(url, realm, credentials);
  }

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) {
    _inner.addProxyCredentials(host, port, realm, credentials);
  }

  @override
  set authenticate(
    Future<bool> Function(Uri url, String scheme, String? realm)? f,
  ) {
    _inner.authenticate = f;
  }

  @override
  set authenticateProxy(
    Future<bool> Function(String host, int port, String scheme, String? realm)?
    f,
  ) {
    _inner.authenticateProxy = f;
  }

  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) {
    _inner.badCertificateCallback = callback;
  }

  @override
  set findProxy(String Function(Uri url)? f) {
    _inner.findProxy = f;
  }

  @override
  set keyLog(void Function(String line)? callback) {
    _inner.keyLog = callback;
  }

  @override
  void close({bool force = false}) {
    _inner.close(force: force);
  }

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) async {
    final req = await _inner.open(method, host, port, path);
    return _CapturingHttpClientRequest(inspector, req, method, req.uri);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final req = await _inner.openUrl(method, url);
    return _CapturingHttpClientRequest(inspector, req, method, url);
  }

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      open('GET', host, port, path);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      open('POST', host, port, path);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      open('PUT', host, port, path);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      open('DELETE', host, port, path);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      open('PATCH', host, port, path);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      open('HEAD', host, port, path);

  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('HEAD', url);
}

class _CapturingHttpClientRequest implements HttpClientRequest {
  _CapturingHttpClientRequest(
    this.inspector,
    this._realRequest,
    this._method,
    this._uri,
  );

  final NetInspector inspector;
  final HttpClientRequest _realRequest;
  final String _method;
  final Uri _uri;

  final List<int> _bodyBytes = [];
  int _totalBytesAdded = 0;

  @override
  Encoding get encoding => _realRequest.encoding;
  @override
  set encoding(Encoding value) => _realRequest.encoding = value;

  @override
  int get contentLength => _realRequest.contentLength;
  @override
  set contentLength(int value) => _realRequest.contentLength = value;

  @override
  bool get bufferOutput => _realRequest.bufferOutput;
  @override
  set bufferOutput(bool value) => _realRequest.bufferOutput = value;

  @override
  bool get followRedirects => _realRequest.followRedirects;
  @override
  set followRedirects(bool value) => _realRequest.followRedirects = value;

  @override
  int get maxRedirects => _realRequest.maxRedirects;
  @override
  set maxRedirects(int value) => _realRequest.maxRedirects = value;

  @override
  bool get persistentConnection => _realRequest.persistentConnection;
  @override
  set persistentConnection(bool value) =>
      _realRequest.persistentConnection = value;

  @override
  HttpHeaders get headers => _realRequest.headers;

  @override
  HttpConnectionInfo? get connectionInfo => _realRequest.connectionInfo;

  @override
  List<Cookie> get cookies => _realRequest.cookies;

  @override
  Future<HttpClientResponse> get done => _realRequest.done;

  @override
  String get method => _method;

  @override
  Uri get uri => _uri;

  @override
  void add(List<int> data) {
    runSafely(inspector, 'io.captureRequestBody', () {
      _totalBytesAdded += data.length;
      final maxBytes = inspector.config.maxBodyBytes;
      if (_bodyBytes.length < maxBytes) {
        final cap = maxBytes - _bodyBytes.length;
        _bodyBytes.addAll(data.length <= cap ? data : data.sublist(0, cap));
      }
    });
    _realRequest.add(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _realRequest.addError(error, stackTrace);
  }

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) async {
    await for (final data in stream) {
      add(data);
    }
  }

  @override
  void write(Object? object) {
    final str = object.toString();
    final bytes = encoding.encode(str);
    add(bytes);
  }

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    final str = objects.join(separator);
    final bytes = encoding.encode(str);
    add(bytes);
  }

  @override
  void writeCharCode(int charCode) {
    final str = String.fromCharCode(charCode);
    final bytes = encoding.encode(str);
    add(bytes);
  }

  @override
  void writeln([Object? object = '']) {
    final str = '$object\n';
    final bytes = encoding.encode(str);
    add(bytes);
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    _realRequest.abort(exception, stackTrace);
  }

  @override
  Future<void> flush() => _realRequest.flush();

  @override
  Future<HttpClientResponse> close() async {
    final startTime = DateTime.now();

    final markerValue = _realRequest.headers.value(
      NetInspectorDedupe.markerHeader,
    );
    if (markerValue != null) {
      try {
        _realRequest.headers.removeAll(NetInspectorDedupe.markerHeader);
      } catch (_) {}
      return _realRequest.close();
    }

    if (!inspector.isCapturing) {
      return _realRequest.close();
    }

    final call = runSafely(
      inspector,
      'io.recordRequest',
      () => _recordRequest(startTime),
    );

    final HttpClientResponse response;
    try {
      response = await _realRequest.close();
    } catch (error, stackTrace) {
      // A real network error: record it, then let the app see it unchanged.
      if (call != null) {
        runSafely(inspector, 'io.recordError', () {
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
    return _CapturingHttpClientResponse(inspector, response, call, startTime);
  }

  NetCall _recordRequest(DateTime startTime) {
    final id = NetInspectorDedupe.generateId();
    final headersMap = <String, String>{};
    _realRequest.headers.forEach((name, values) {
      if (name.toLowerCase() != NetInspectorDedupe.markerHeader) {
        headersMap[name] = values.join(', ');
      }
    });

    final bodyData = _bodyBytes.isNotEmpty ? List<int>.from(_bodyBytes) : null;

    final call = NetCall(
      id: id,
      requestTime: startTime,
      request: NetRequest(
        method: _method,
        uri: _uri,
        headers: headersMap,
        body: bodyData,
        size: _totalBytesAdded > 0 ? _totalBytesAdded : contentLength,
        graphqlOperationName: NetRequest.detectGraphQLOperation(bodyData),
      ),
      state: NetCallState.pending,
    );
    inspector.addCall(call);
    return call;
  }
}

class _CapturingHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _CapturingHttpClientResponse(
    this.inspector,
    this._realResponse,
    this._call,
    this._startTime,
  );

  final NetInspector inspector;
  final HttpClientResponse _realResponse;
  final NetCall _call;
  final DateTime _startTime;

  @override
  int get statusCode => _realResponse.statusCode;

  @override
  String get reasonPhrase => _realResponse.reasonPhrase;

  @override
  int get contentLength => _realResponse.contentLength;

  @override
  HttpHeaders get headers => _realResponse.headers;

  @override
  bool get isRedirect => _realResponse.isRedirect;

  @override
  List<RedirectInfo> get redirects => _realResponse.redirects;

  @override
  bool get persistentConnection => _realResponse.persistentConnection;

  @override
  X509Certificate? get certificate => _realResponse.certificate;

  @override
  HttpConnectionInfo? get connectionInfo => _realResponse.connectionInfo;

  @override
  List<Cookie> get cookies => _realResponse.cookies;

  @override
  Future<Socket> detachSocket() => _realResponse.detachSocket();

  @override
  HttpClientResponseCompressionState get compressionState =>
      _realResponse.compressionState;

  @override
  Future<HttpClientResponse> redirect([
    String? method,
    Uri? url,
    bool? followRedirects,
  ]) => _realResponse.redirect(method, url, followRedirects);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final responseBytes = <int>[];
    var totalSize = 0;
    final maxBytes =
        runSafely(
          inspector,
          'io.config',
          () => inspector.config.maxBodyBytes,
        ) ??
        0;

    return _realResponse.listen(
      (chunk) {
        runSafely(inspector, 'io.recordChunk', () {
          totalSize += chunk.length;
          if (responseBytes.length < maxBytes) {
            final cap = maxBytes - responseBytes.length;
            responseBytes.addAll(
              chunk.length <= cap ? chunk : chunk.sublist(0, cap),
            );
          }
        });
        onData?.call(chunk);
      },
      onError: (Object error, StackTrace stackTrace) {
        runSafely(inspector, 'io.recordStreamError', () {
          inspector.updateCall(
            _call.markFailed(
              NetError(
                message: error.toString(),
                error: error,
                stackTrace: stackTrace,
              ),
              duration: DateTime.now().difference(_startTime),
            ),
          );
        });
        if (onError != null) {
          if (onError is void Function(Object, StackTrace)) {
            onError(error, stackTrace);
          } else if (onError is void Function(Object)) {
            onError(error);
          } else {
            (onError as Function)(error, stackTrace);
          }
        }
      },
      onDone: () {
        runSafely(inspector, 'io.recordResponse', () {
          final headersMap = <String, String>{};
          _realResponse.headers.forEach((name, values) {
            if (name.toLowerCase() != NetInspectorDedupe.markerHeader) {
              headersMap[name] = values.join(', ');
            }
          });
          inspector.updateCall(
            _call.markCompleted(
              NetResponse(
                statusCode: _realResponse.statusCode,
                statusMessage: _realResponse.reasonPhrase,
                headers: headersMap,
                body: responseBytes,
                size: totalSize > 0 ? totalSize : _realResponse.contentLength,
              ),
              duration: DateTime.now().difference(_startTime),
            ),
          );
        });
        onDone?.call();
      },
      cancelOnError: cancelOnError,
    );
  }
}
