import 'dart:convert';

import '../core/config.dart';
import '../core/models/net_call.dart';
import '../core/redactor.dart';
import 'truncate.dart';

/// Converts captured network calls into copyable cURL commands.
class CurlExporter {
  /// Exports [call] as a formatted cURL string.
  ///
  /// Redaction rules apply unless [includeSecrets] is explicitly set to true.
  /// The request body is shortened to [maxBodyChars] characters if given.
  static String export(
    NetCall call, {
    required InspectorConfig config,
    bool includeSecrets = false,
    int? maxBodyChars,
  }) {
    final method = call.request.method.toUpperCase();
    final uri = call.request.uri.toString();
    final buffer = StringBuffer();

    buffer.write("curl -X $method '$uri'");

    final Map<String, String> headers;
    if (includeSecrets) {
      headers = call.request.headers;
    } else {
      headers = Redactor.redactHeaders(
        headers: call.request.headers,
        visibility: config.headerVisibility,
        sensitiveHeaders: config.sensitiveHeaders,
      );
    }

    headers.forEach((key, value) {
      final escapedVal = value.replaceAll("'", r"\'");
      buffer.write(" \\\n  -H '$key: $escapedVal'");
    });

    if (call.request.body != null && call.request.body!.isNotEmpty) {
      List<int>? bodyBytes = call.request.body;
      if (!includeSecrets) {
        bodyBytes = Redactor.redactBody(
          bodyBytes: bodyBytes,
          redactKeys: config.redactBodyKeys,
        );
      }

      if (bodyBytes != null && bodyBytes.isNotEmpty) {
        try {
          final text = capExportText(utf8.decode(bodyBytes), maxBodyChars);
          final escapedBody = text.replaceAll("'", r"\'");
          buffer.write(" \\\n  --data-raw '$escapedBody'");
        } catch (_) {
          buffer.write(" \\\n  --data-binary '[binary data]'");
        }
      }
    }

    return buffer.toString();
  }
}
