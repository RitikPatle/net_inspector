import 'dart:convert';

import 'package:flutter/foundation.dart';

/// An HTTP request captured by NetInspector.
@immutable
class NetRequest {
  /// Creates a captured request.
  const NetRequest({
    required this.method,
    required this.uri,
    this.headers = const {},
    this.body,
    this.size,
    this.graphqlOperationName,
  });

  /// The HTTP method (e.g. 'GET', 'POST', 'PUT', 'DELETE').
  final String method;

  /// The target URI of the request.
  final Uri uri;

  /// The HTTP request headers as key-value pairs.
  final Map<String, String> headers;

  /// The raw request body bytes, if available.
  final List<int>? body;

  /// The size of the request body in bytes, if available.
  final int? size;

  /// The detected GraphQL operation name (e.g. 'GetUserProfile'), if applicable.
  final String? graphqlOperationName;

  /// Whether this request appears to be a GraphQL operation.
  bool get isGraphQL => graphqlOperationName != null;

  /// Detects GraphQL operation name from request body bytes.
  static String? detectGraphQLOperation(List<int>? bodyBytes) {
    if (bodyBytes == null || bodyBytes.isEmpty) return null;
    try {
      final text = utf8.decode(bodyBytes);
      final json = jsonDecode(text);
      if (json is Map<String, dynamic>) {
        final op = json['operationName'];
        if (op != null && op.toString().isNotEmpty) {
          return op.toString();
        }
        final query = json['query'];
        if (query is String) {
          final match = RegExp(
            r'^(query|mutation|subscription)\s+([A-Za-z0-9_]+)',
            caseSensitive: false,
          ).firstMatch(query.trim());
          if (match != null && match.groupCount >= 2) {
            return match.group(2);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Returns a copy of this request with overridden fields.
  NetRequest copyWith({
    String? method,
    Uri? uri,
    Map<String, String>? headers,
    List<int>? body,
    int? size,
    String? graphqlOperationName,
  }) {
    return NetRequest(
      method: method ?? this.method,
      uri: uri ?? this.uri,
      headers: headers ?? this.headers,
      body: body ?? this.body,
      size: size ?? this.size,
      graphqlOperationName: graphqlOperationName ?? this.graphqlOperationName,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetRequest &&
          other.method == method &&
          other.uri == uri &&
          mapEquals(other.headers, headers) &&
          listEquals(other.body, body) &&
          other.size == size &&
          other.graphqlOperationName == graphqlOperationName;

  @override
  int get hashCode => Object.hash(
    method,
    uri,
    Object.hashAllUnordered(
      headers.entries.map((e) => Object.hash(e.key.toLowerCase(), e.value)),
    ),
    body == null ? null : Object.hashAll(body!),
    size,
    graphqlOperationName,
  );
}
