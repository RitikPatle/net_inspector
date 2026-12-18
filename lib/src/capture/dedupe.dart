import 'dart:math';

/// Utility for deduplication and marker header handling.
///
/// When an explicit adapter (such as Dio or package:http interceptor)
/// captures a request, it attaches [markerHeader]. The global `HttpOverrides`
/// checks for this header, strips it before sending the request on the wire,
/// and skips recording to prevent double-capture.
class NetInspectorDedupe {
  /// Header key attached by explicit adapters to prevent global hook duplication.
  static const String markerHeader = 'x-net-inspector-id';

  static final Random _random = Random();
  static int _counter = 0;

  /// Generates a unique string ID for network calls.
  static String generateId() {
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final count = _counter++;
    final rand = _random.nextInt(10000);
    return '${timestamp}_${count}_$rand';
  }

  /// Checks if [headers] contains [markerHeader] (case-insensitively).
  static bool hasMarker(Map<String, dynamic> headers) {
    return headers.keys.any((k) => k.toLowerCase() == markerHeader);
  }

  /// Extracts the call ID from [markerHeader] if present in [headers].
  static String? getMarkerId(Map<String, dynamic> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == markerHeader) {
        return entry.value?.toString();
      }
    }
    return null;
  }
}
