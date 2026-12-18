import 'dart:convert';

import '../core/config.dart';
import '../core/models/net_call.dart';
import '../core/redactor.dart';
import 'truncate.dart';

/// Exports captured network calls into human-readable plain text format.
class TextExporter {
  /// Converts [call] into a readable plain text summary string.
  static String export(
    NetCall call, {
    required InspectorConfig config,
    bool includeSecrets = false,
    int? maxBodyChars,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('=== NetInspector Call Log ===');
    buffer.writeln('ID: ${call.id}');
    buffer.writeln('Time: ${call.requestTime.toIso8601String()}');
    buffer.writeln('Method: ${call.request.method}');
    buffer.writeln('URL: ${call.request.uri}');
    buffer.writeln('Duration: ${call.duration?.inMilliseconds ?? 0} ms');
    buffer.writeln();

    buffer.writeln('--- Request Headers ---');
    final reqHeaders = includeSecrets
        ? call.request.headers
        : Redactor.redactHeaders(
            headers: call.request.headers,
            visibility: config.headerVisibility,
            sensitiveHeaders: config.sensitiveHeaders,
          );
    reqHeaders.forEach((k, v) => buffer.writeln('$k: $v'));
    buffer.writeln();

    if (call.request.body != null && call.request.body!.isNotEmpty) {
      buffer.writeln('--- Request Body ---');
      final bytes = includeSecrets
          ? call.request.body
          : Redactor.redactBody(
              bodyBytes: call.request.body,
              redactKeys: config.redactBodyKeys,
            );
      if (bytes != null) {
        try {
          buffer.writeln(capExportText(utf8.decode(bytes), maxBodyChars));
        } catch (_) {
          buffer.writeln('[binary data: ${bytes.length} bytes]');
        }
      }
      buffer.writeln();
    }

    if (call.response != null) {
      final resp = call.response!;
      buffer.writeln('--- Response ---');
      buffer.writeln('Status: ${resp.statusCode} ${resp.statusMessage ?? ''}');
      buffer.writeln('--- Response Headers ---');
      final respHeaders = includeSecrets
          ? resp.headers
          : Redactor.redactHeaders(
              headers: resp.headers,
              visibility: config.headerVisibility,
              sensitiveHeaders: config.sensitiveHeaders,
            );
      respHeaders.forEach((k, v) => buffer.writeln('$k: $v'));
      buffer.writeln();

      if (resp.body != null && resp.body!.isNotEmpty) {
        buffer.writeln('--- Response Body ---');
        final bytes = includeSecrets
            ? resp.body
            : Redactor.redactBody(
                bodyBytes: resp.body,
                redactKeys: config.redactBodyKeys,
              );
        if (bytes != null) {
          try {
            buffer.writeln(capExportText(utf8.decode(bytes), maxBodyChars));
          } catch (_) {
            buffer.writeln('[binary data: ${bytes.length} bytes]');
          }
        }
        buffer.writeln();
      }
    }

    if (call.error != null) {
      buffer.writeln('--- Error ---');
      buffer.writeln(call.error!.message);
      if (call.error!.error != null) {
        buffer.writeln('Underlying: ${call.error!.error}');
      }
      if (call.error!.stackTrace != null) {
        buffer.writeln('StackTrace: ${call.error!.stackTrace}');
      }
      buffer.writeln();
    }

    return buffer.toString();
  }

  /// Converts multiple [calls] into a single plain text report.
  static String exportSummary(
    List<NetCall> calls, {
    required InspectorConfig config,
    bool includeSecrets = false,
    int? maxBodyChars,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('NetInspector Export (${calls.length} calls)\n');
    for (final call in calls) {
      buffer.writeln(
        export(
          call,
          config: config,
          includeSecrets: includeSecrets,
          maxBodyChars: maxBodyChars,
        ),
      );
      buffer.writeln('==============================================\n');
    }
    return buffer.toString();
  }
}
