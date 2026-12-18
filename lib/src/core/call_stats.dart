import 'package:flutter/foundation.dart';

import 'models/net_call.dart';

/// How many calls fall into each result group.
///
/// - **passed**: HTTP 2xx.
/// - **unusual**: not an error, but not a plain success either: 1xx and 3xx
///   (redirects). Shown in yellow.
/// - **failed**: HTTP 4xx and 5xx, and calls that failed with no response
///   (timeout, no connection, cancelled).
/// - **pending**: still waiting for a response.
@immutable
class CallStats {
  /// Creates stats with the given counts.
  const CallStats({
    this.passed = 0,
    this.unusual = 0,
    this.failed = 0,
    this.pending = 0,
  });

  /// Counts the calls in [calls].
  factory CallStats.of(Iterable<NetCall> calls) {
    var passed = 0;
    var unusual = 0;
    var failed = 0;
    var pending = 0;
    for (final call in calls) {
      switch (classify(call)) {
        case CallResult.passed:
          passed++;
        case CallResult.unusual:
          unusual++;
        case CallResult.failed:
          failed++;
        case CallResult.pending:
          pending++;
      }
    }
    return CallStats(
      passed: passed,
      unusual: unusual,
      failed: failed,
      pending: pending,
    );
  }

  /// Which group [call] belongs to.
  static CallResult classify(NetCall call) {
    if (call.isPending) return CallResult.pending;
    final response = call.response;
    if (call.isFailed || response == null) return CallResult.failed;
    final code = response.statusCode;
    if (code >= 200 && code < 300) return CallResult.passed;
    if (code >= 400) return CallResult.failed;
    return CallResult.unusual;
  }

  /// Number of 2xx calls.
  final int passed;

  /// Number of 1xx and 3xx calls.
  final int unusual;

  /// Number of 4xx, 5xx and no-response failures.
  final int failed;

  /// Number of calls still in flight.
  final int pending;

  /// All calls counted.
  int get total => passed + unusual + failed + pending;

  @override
  bool operator ==(Object other) =>
      other is CallStats &&
      other.passed == passed &&
      other.unusual == unusual &&
      other.failed == failed &&
      other.pending == pending;

  @override
  int get hashCode => Object.hash(passed, unusual, failed, pending);
}

/// The result group of one call, see [CallStats].
enum CallResult {
  /// HTTP 2xx.
  passed,

  /// 1xx and 3xx.
  unusual,

  /// 4xx, 5xx and calls with no response.
  failed,

  /// Waiting for a response.
  pending,
}
