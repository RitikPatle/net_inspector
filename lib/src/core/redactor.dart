import 'dart:convert';

import 'config.dart';

/// Redacts sensitive headers and body JSON keys in captured requests and responses.
class Redactor {
  /// Redacts headers based on [visibility] and [sensitiveHeaders].
  static Map<String, String> redactHeaders({
    required Map<String, String> headers,
    required HeaderVisibility visibility,
    required Set<String> sensitiveHeaders,
    String mask = InspectorConfig.mask,
  }) {
    switch (visibility) {
      case HeaderVisibility.hide:
        return const {};
      case HeaderVisibility.show:
        return Map<String, String>.unmodifiable(headers);
      case HeaderVisibility.mask:
        final lowerSensitive = sensitiveHeaders
            .map((h) => h.toLowerCase())
            .toSet();
        final result = <String, String>{};
        headers.forEach((key, value) {
          if (lowerSensitive.contains(key.toLowerCase())) {
            result[key] = mask;
          } else {
            result[key] = value;
          }
        });
        return Map<String, String>.unmodifiable(result);
    }
  }

  /// Recursively masks values for matching keys in a decoded JSON object.
  ///
  /// Matching keys are compared case-insensitively against [redactKeys].
  static Object? redactJson(
    Object? jsonObject,
    Set<String> redactKeys, {
    String mask = InspectorConfig.mask,
  }) {
    final lowerRedactKeys = redactKeys.map((k) => k.toLowerCase()).toSet();
    return _redactJsonInternal(jsonObject, lowerRedactKeys, mask);
  }

  static Object? _redactJsonInternal(
    Object? jsonObject,
    Set<String> lowerRedactKeys,
    String mask,
  ) {
    if (jsonObject is Map) {
      final result = <String, Object?>{};
      jsonObject.forEach((key, value) {
        final keyStr = key.toString();
        if (lowerRedactKeys.contains(keyStr.toLowerCase())) {
          result[keyStr] = mask;
        } else {
          result[keyStr] = _redactJsonInternal(value, lowerRedactKeys, mask);
        }
      });
      return result;
    } else if (jsonObject is List) {
      return jsonObject
          .map((item) => _redactJsonInternal(item, lowerRedactKeys, mask))
          .toList();
    }
    return jsonObject;
  }

  /// Attempts to parse [bodyBytes] as JSON and recursively mask sensitive keys.
  ///
  /// If [bodyBytes] is null, empty, or not valid JSON, it is returned untouched.
  static List<int>? redactBody({
    required List<int>? bodyBytes,
    required Set<String> redactKeys,
    String mask = InspectorConfig.mask,
  }) {
    if (bodyBytes == null || bodyBytes.isEmpty) return bodyBytes;

    try {
      final text = utf8.decode(bodyBytes);
      final jsonObject = jsonDecode(text);
      final redacted = redactJson(jsonObject, redactKeys, mask: mask);
      final encodedStr = jsonEncode(redacted);
      return utf8.encode(encodedStr);
    } catch (_) {
      // Not valid UTF-8 or JSON; leave untouched.
      return bodyBytes;
    }
  }

  /// Attempts to parse [text] as JSON and recursively mask sensitive keys.
  ///
  /// Returns redacted JSON string if valid JSON, otherwise returns [text] untouched.
  static String redactJsonString({
    required String text,
    required Set<String> redactKeys,
    String mask = InspectorConfig.mask,
  }) {
    try {
      final jsonObject = jsonDecode(text);
      final redacted = redactJson(jsonObject, redactKeys, mask: mask);
      return jsonEncode(redacted);
    } catch (_) {
      return text;
    }
  }
}
