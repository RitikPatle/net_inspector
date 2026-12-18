import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';
import 'package:net_inspector/src/core/call_stats.dart';

NetCall _call({int? status, NetCallState? state, bool error = false}) {
  return NetCall(
    id: '1',
    requestTime: DateTime(2026),
    request: NetRequest(method: 'GET', uri: Uri.parse('https://x.test/a')),
    state:
        state ??
        (error
            ? NetCallState.failed
            : status == null
            ? NetCallState.pending
            : NetCallState.done),
    response: status == null ? null : NetResponse(statusCode: status),
    error: error ? const NetError(message: 'boom') : null,
  );
}

void main() {
  group('CallStats.classify', () {
    test('2xx is passed', () {
      expect(CallStats.classify(_call(status: 200)), CallResult.passed);
      expect(CallStats.classify(_call(status: 204)), CallResult.passed);
    });

    test('1xx and 3xx are unusual', () {
      expect(CallStats.classify(_call(status: 302)), CallResult.unusual);
      expect(CallStats.classify(_call(status: 304)), CallResult.unusual);
      expect(CallStats.classify(_call(status: 101)), CallResult.unusual);
    });

    test('4xx, 5xx and errors without a response are failed', () {
      expect(CallStats.classify(_call(status: 404)), CallResult.failed);
      expect(CallStats.classify(_call(status: 500)), CallResult.failed);
      expect(CallStats.classify(_call(error: true)), CallResult.failed);
    });

    test('a call with no response yet is pending', () {
      expect(CallStats.classify(_call()), CallResult.pending);
    });
  });

  test('CallStats.of counts every group and the total', () {
    final stats = CallStats.of([
      _call(status: 200),
      _call(status: 201),
      _call(status: 301),
      _call(status: 404),
      _call(error: true),
      _call(),
    ]);
    expect(stats.passed, 2);
    expect(stats.unusual, 1);
    expect(stats.failed, 2);
    expect(stats.pending, 1);
    expect(stats.total, 6);
    expect(
      stats,
      const CallStats(passed: 2, unusual: 1, failed: 2, pending: 1),
    );
  });

  test('no calls: all zero', () {
    expect(CallStats.of(const []).total, 0);
  });
}
