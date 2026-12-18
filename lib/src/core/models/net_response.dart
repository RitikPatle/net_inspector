import 'package:flutter/foundation.dart';

/// An HTTP response captured by NetInspector.
@immutable
class NetResponse {
  /// Creates a captured response.
  const NetResponse({
    required this.statusCode,
    this.statusMessage,
    this.headers = const {},
    this.body,
    this.size,
  });

  /// The HTTP status code (e.g. 200, 404, 500).
  final int statusCode;

  /// The HTTP status message or reason phrase (e.g. 'OK', 'Not Found').
  final String? statusMessage;

  /// The HTTP response headers as key-value pairs.
  final Map<String, String> headers;

  /// The raw response body bytes, if available.
  final List<int>? body;

  /// The size of the response body in bytes, if available.
  final int? size;

  /// Whether the status code indicates success (200-299).
  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// Whether the status code indicates a redirect (300-399).
  bool get isRedirect => statusCode >= 300 && statusCode < 400;

  /// Whether the status code indicates a client error (400-499).
  bool get isClientError => statusCode >= 400 && statusCode < 500;

  /// Whether the status code indicates a server error (500-599).
  bool get isServerError => statusCode >= 500 && statusCode < 600;

  /// Returns a copy of this response with overridden fields.
  NetResponse copyWith({
    int? statusCode,
    String? statusMessage,
    Map<String, String>? headers,
    List<int>? body,
    int? size,
  }) {
    return NetResponse(
      statusCode: statusCode ?? this.statusCode,
      statusMessage: statusMessage ?? this.statusMessage,
      headers: headers ?? this.headers,
      body: body ?? this.body,
      size: size ?? this.size,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetResponse &&
          other.statusCode == statusCode &&
          other.statusMessage == statusMessage &&
          mapEquals(other.headers, headers) &&
          listEquals(other.body, body) &&
          other.size == size;

  @override
  int get hashCode => Object.hash(
    statusCode,
    statusMessage,
    Object.hashAllUnordered(
      headers.entries.map((e) => Object.hash(e.key.toLowerCase(), e.value)),
    ),
    body == null ? null : Object.hashAll(body!),
    size,
  );
}
