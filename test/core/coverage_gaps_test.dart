import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';
import 'package:net_inspector/src/core/call_stats.dart';

NetCall _call(String id) => NetCall(
  id: id,
  requestTime: DateTime(2026),
  request: NetRequest(method: 'GET', uri: Uri.parse('http://a.test/$id')),
  state: NetCallState.pending,
);

void main() {
  group('value equality and copyWith', () {
    test('NetError', () {
      final st = StackTrace.current;
      final e = NetError(message: 'm', error: 'x', stackTrace: st);
      expect(e.copyWith(), e);
      expect(e.copyWith(message: 'n').message, 'n');
      expect(e.copyWith(error: 'y').error, 'y');
      expect(e.copyWith(stackTrace: StackTrace.empty).stackTrace, isNot(st));
      expect(e.copyWith(message: 'n'), isNot(e));
    });

    test('NetRequest', () {
      final r = NetRequest(method: 'GET', uri: Uri.parse('http://a.test'));
      final c = r.copyWith(
        method: 'POST',
        uri: Uri.parse('http://b.test'),
        headers: {'a': 'b'},
        body: [1],
        size: 1,
        graphqlOperationName: 'Op',
      );
      expect(c.method, 'POST');
      expect(c.uri.host, 'b.test');
      expect(c.headers, {'a': 'b'});
      expect(c.body, [1]);
      expect(c.size, 1);
      expect(c.graphqlOperationName, 'Op');
      expect(r.copyWith(), r);
    });

    test('NetResponse', () {
      const r = NetResponse(statusCode: 200);
      final c = r.copyWith(
        statusCode: 404,
        statusMessage: 'NF',
        headers: {'a': 'b'},
        body: [1],
        size: 1,
      );
      expect(c.statusCode, 404);
      expect(c.statusMessage, 'NF');
      expect(c.headers, {'a': 'b'});
      expect(c.body, [1]);
      expect(c.size, 1);
      expect(r.copyWith(), r);
      expect(c, isNot(r));
      expect(c.hashCode, isNot(r.hashCode));
    });

    test('InspectorSettings', () {
      const s = InspectorSettings();
      final c = s.copyWith(
        enabled: false,
        shakeToOpen: false,
        showFloatingBubble: false,
        capturePaused: true,
      );
      expect(c, isNot(s));
      expect(c.hashCode, isNot(s.hashCode));
      expect(s.copyWith(), s);
      expect(c.enabled, isFalse);
      expect(c.capturePaused, isTrue);
    });

    test('CallStats', () {
      expect(const CallStats(passed: 1), const CallStats(passed: 1));
      expect(const CallStats(passed: 1), isNot(const CallStats(failed: 1)));
      expect(
        const CallStats(passed: 1).hashCode,
        const CallStats(passed: 1).hashCode,
      );
    });
  });

  group('CallStore', () {
    test('add of an existing id updates, update of unknown id adds', () {
      final store = CallStore();
      store.add(_call('1'));
      store.add(_call('1').copyWith(state: NetCallState.done));
      expect(store.count, 1);
      expect(store.getById('1')!.isDone, isTrue);
      store.update(_call('2'));
      expect(store.count, 2);
    });

    test('dispose closes the stream', () async {
      final store = CallStore();
      final done = store.callsStream.isEmpty;
      store.dispose();
      expect(await done, isTrue);
    });
  });

  test('markFailed computes a duration when none is given', () {
    final failed = _call('1').markFailed(const NetError(message: 'x'));
    expect(failed.isFailed, isTrue);
    expect(failed.duration, isNotNull);
  });

  test('redactJsonString leaves non-JSON untouched', () {
    expect(
      Redactor.redactJsonString(text: 'not json', redactKeys: {'a'}),
      'not json',
    );
    expect(
      jsonDecode(
        Redactor.redactJsonString(text: '{"a":1,"b":2}', redactKeys: {'a'}),
      ),
      {'a': InspectorConfig.mask, 'b': 2},
    );
  });
}
