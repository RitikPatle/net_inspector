import 'dart:convert';
import 'dart:io';

/// The detected type of a request or response body.
enum BodyType {
  /// JSON text content.
  json,

  /// Plain text or other text-based content (XML, HTML, CSS, CSV, etc.).
  text,

  /// Image data (PNG, JPEG, GIF, WebP, SVG, etc.).
  image,

  /// Binary or unstructured data.
  binary,
}

/// The decoded representation of a captured request or response body.
class DecodedBody {
  /// Creates a decoded body container.
  const DecodedBody({
    required this.bytes,
    required this.type,
    required this.rawLength,
    this.text,
    this.isTruncated = false,
    this.isGzipped = false,
  });

  /// The raw or capped body bytes (decompressed if gzipped).
  final List<int> bytes;

  /// The detected type of body content.
  final BodyType type;

  /// The total size in bytes before truncation or decompression.
  final int rawLength;

  /// The body as a string, if decodable as text.
  final String? text;

  /// Whether the body exceeded maximum configured byte limit and was truncated.
  final bool isTruncated;

  /// Whether the body was originally gzip compressed.
  final bool isGzipped;

  /// Whether this body is valid JSON.
  bool get isJson => type == BodyType.json;

  /// Whether this body is displayable text.
  bool get isText => type == BodyType.text || type == BodyType.json;

  /// Formats JSON text with 2-space indentation if valid JSON, or returns null.
  String? get formattedJson {
    if (text == null) return null;
    return BodyCodec.tryFormatJson(text!);
  }
}

/// Utility for decoding, decompressing, truncating and classifying bodies.
class BodyCodec {
  /// Decodes, decompresses (if gzip), caps at [maxBodyBytes], and classifies [rawBytes].
  static DecodedBody decode({
    required List<int>? rawBytes,
    required int maxBodyBytes,
    Map<String, String>? headers,
  }) {
    if (rawBytes == null || rawBytes.isEmpty) {
      return const DecodedBody(
        bytes: [],
        type: BodyType.binary,
        rawLength: 0,
        text: '',
      );
    }

    final rawLength = rawBytes.length;
    var bytes = rawBytes;
    var isGzipped = false;

    // Decompress gzip if header or magic bytes match
    final encoding = _findHeader(headers, 'content-encoding')?.toLowerCase();
    final hasGzipHeader = encoding?.contains('gzip') ?? false;
    final hasGzipMagic =
        rawBytes.length >= 2 && rawBytes[0] == 0x1f && rawBytes[1] == 0x8b;

    if (hasGzipHeader || hasGzipMagic) {
      try {
        bytes = gzip.decode(rawBytes);
        isGzipped = true;
      } catch (_) {
        // Fallback to raw bytes if gzip decoding fails
        bytes = rawBytes;
      }
    }

    var isTruncated = false;
    if (maxBodyBytes > 0 && bytes.length > maxBodyBytes) {
      bytes = bytes.sublist(0, maxBodyBytes);
      isTruncated = true;
    }

    final contentType = _findHeader(headers, 'content-type')?.toLowerCase();
    final bodyType = _detectBodyType(bytes, contentType);

    String? text;
    if (bodyType == BodyType.json || bodyType == BodyType.text) {
      try {
        text = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        text = null;
      }
    }

    return DecodedBody(
      bytes: bytes,
      type: bodyType,
      rawLength: rawLength,
      text: text,
      isTruncated: isTruncated,
      isGzipped: isGzipped,
    );
  }

  /// Attempts to pretty-print a JSON string with 2-space indentation.
  ///
  /// Returns null if [text] is not valid JSON.
  static String? tryFormatJson(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    // Quick check to avoid decoding non-JSON text
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      return null;
    }

    try {
      final decoded = jsonDecode(trimmed);
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(decoded);
    } catch (_) {
      return null;
    }
  }

  static BodyType _detectBodyType(List<int> bytes, String? contentType) {
    if (contentType != null) {
      if (contentType.contains('application/json') ||
          contentType.contains('+json')) {
        return BodyType.json;
      }
      if (contentType.contains('image/')) {
        return BodyType.image;
      }
      if (contentType.contains('text/') ||
          contentType.contains('xml') ||
          contentType.contains('javascript') ||
          contentType.contains('x-www-form-urlencoded')) {
        return _isJsonContent(bytes) ? BodyType.json : BodyType.text;
      }
    }

    if (_isJsonContent(bytes)) {
      return BodyType.json;
    }

    if (_isTextBytes(bytes)) {
      return BodyType.text;
    }

    return BodyType.binary;
  }

  static bool _isJsonContent(List<int> bytes) {
    if (bytes.isEmpty) return false;
    try {
      final str = utf8.decode(bytes).trim();
      if (!str.startsWith('{') && !str.startsWith('[')) return false;
      jsonDecode(str);
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool _isTextBytes(List<int> bytes) {
    if (bytes.isEmpty) return true;
    // Inspect sample of up to 512 bytes for control chars (excluding tab, LF, CR)
    final sampleLength = bytes.length < 512 ? bytes.length : 512;
    for (var i = 0; i < sampleLength; i++) {
      final b = bytes[i];
      if (b < 9 || (b > 13 && b < 32)) {
        return false;
      }
    }
    return true;
  }

  static String? _findHeader(Map<String, String>? headers, String name) {
    if (headers == null) return null;
    final lowerName = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lowerName) {
        return entry.value;
      }
    }
    return null;
  }
}
