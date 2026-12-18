import 'package:flutter/foundation.dart';

import 'models/net_response.dart';

/// A rule matching request URIs to return stubbed responses or simulate latency.
@immutable
class MockResponseRule {
  /// Creates a mock response rule.
  const MockResponseRule({required this.urlPattern, this.response, this.delay});

  /// Pattern matched against the full request URI.
  final Pattern urlPattern;

  /// Mocked HTTP response to return if matched.
  final NetResponse? response;

  /// Artificial latency delay applied if matched.
  final Duration? delay;

  /// Checks if [uri] matches [urlPattern].
  bool matches(Uri uri) {
    final uriStr = uri.toString();
    if (urlPattern is String) {
      return uriStr.contains(urlPattern as String);
    } else if (urlPattern is RegExp) {
      return (urlPattern as RegExp).hasMatch(uriStr);
    }
    return false;
  }
}
