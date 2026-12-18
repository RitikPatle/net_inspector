import 'dart:convert';

import '../core/config.dart';
import '../core/models/net_call.dart';
import '../core/redactor.dart';
import 'truncate.dart';

/// Exports captured network calls in HAR 1.2 JSON format.
class HarExporter {
  /// Converts [calls] into a HAR 1.2 JSON string.
  ///
  /// Redaction applies to all headers and bodies unless [includeSecrets] is true.
  /// Body strings are capped to [maxBodyChars] if specified.
  static String export(
    List<NetCall> calls, {
    required InspectorConfig config,
    bool includeSecrets = false,
    int? maxBodyChars,
  }) {
    final entries = calls
        .map((c) => _buildEntry(c, config, includeSecrets, maxBodyChars))
        .toList();

    final harMap = {
      'log': {
        'version': '1.2',
        'creator': {'name': 'NetInspector', 'version': '0.1.0'},
        'entries': entries,
      },
    };

    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(harMap);
  }

  static Map<String, dynamic> _buildEntry(
    NetCall call,
    InspectorConfig config,
    bool includeSecrets,
    int? maxBodyChars,
  ) {
    final reqHeaders = includeSecrets
        ? call.request.headers
        : Redactor.redactHeaders(
            headers: call.request.headers,
            visibility: config.headerVisibility,
            sensitiveHeaders: config.sensitiveHeaders,
          );

    final reqHeadersList = reqHeaders.entries
        .map((e) => {'name': e.key, 'value': e.value})
        .toList();

    final queryParams = call.request.uri.queryParameters.entries
        .map((e) => {'name': e.key, 'value': e.value})
        .toList();

    String? reqBodyText;
    if (call.request.body != null && call.request.body!.isNotEmpty) {
      final bytes = includeSecrets
          ? call.request.body
          : Redactor.redactBody(
              bodyBytes: call.request.body,
              redactKeys: config.redactBodyKeys,
            );
      if (bytes != null) {
        try {
          reqBodyText = capExportText(utf8.decode(bytes), maxBodyChars);
        } catch (_) {
          reqBodyText = '[binary data]';
        }
      }
    }

    final postData = reqBodyText != null
        ? {
            'mimeType':
                call.request.headers['content-type'] ??
                'application/octet-stream',
            'text': reqBodyText,
          }
        : null;

    Map<String, dynamic> responseMap;
    if (call.response != null) {
      final resp = call.response!;
      final respHeaders = includeSecrets
          ? resp.headers
          : Redactor.redactHeaders(
              headers: resp.headers,
              visibility: config.headerVisibility,
              sensitiveHeaders: config.sensitiveHeaders,
            );

      final respHeadersList = respHeaders.entries
          .map((e) => {'name': e.key, 'value': e.value})
          .toList();

      String? respBodyText;
      if (resp.body != null && resp.body!.isNotEmpty) {
        final bytes = includeSecrets
            ? resp.body
            : Redactor.redactBody(
                bodyBytes: resp.body,
                redactKeys: config.redactBodyKeys,
              );
        if (bytes != null) {
          try {
            respBodyText = capExportText(utf8.decode(bytes), maxBodyChars);
          } catch (_) {
            respBodyText = '[binary data]';
          }
        }
      }

      responseMap = {
        'status': resp.statusCode,
        'statusText': resp.statusMessage ?? '',
        'httpVersion': 'HTTP/1.1',
        'headers': respHeadersList,
        'cookies': <dynamic>[],
        'content': {
          'size': resp.size ?? resp.body?.length ?? 0,
          'mimeType':
              resp.headers['content-type'] ?? 'application/octet-stream',
          'text': respBodyText ?? '',
        },
        'redirectURL': '',
        'headersSize': -1,
        'bodySize': resp.size ?? resp.body?.length ?? 0,
      };
    } else {
      responseMap = {
        'status': 0,
        'statusText': call.error?.message ?? 'Failed',
        'httpVersion': 'HTTP/1.1',
        'headers': <dynamic>[],
        'cookies': <dynamic>[],
        'content': {'size': 0, 'mimeType': 'text/plain', 'text': ''},
        'redirectURL': '',
        'headersSize': -1,
        'bodySize': 0,
      };
    }

    return {
      'startedDateTime': call.requestTime.toUtc().toIso8601String(),
      'time': call.duration?.inMilliseconds ?? 0,
      'request': {
        'method': call.request.method,
        'url': call.request.uri.toString(),
        'httpVersion': 'HTTP/1.1',
        'headers': reqHeadersList,
        'queryString': queryParams,
        'cookies': <dynamic>[],
        'headersSize': -1,
        'bodySize': call.request.size ?? call.request.body?.length ?? 0,
        // ignore: use_null_aware_elements
        if (postData != null) 'postData': postData,
      },
      'response': responseMap,
      'cache': <String, dynamic>{},
      'timings': {
        'send': 0,
        'wait': call.duration?.inMilliseconds ?? 0,
        'receive': 0,
      },
    };
  }
}
