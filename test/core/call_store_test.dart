import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('CallStore', () {
    final sampleReq = NetRequest(
      method: 'GET',
      uri: Uri.parse('https://example.com'),
    );

    NetCall makeCall(String id) {
      return NetCall(id: id, requestTime: DateTime.now(), request: sampleReq);
    }

    test('stores calls newest first', () {
      final store = CallStore(maxCalls: 10);
      final c1 = makeCall('1');
      final c2 = makeCall('2');

      store.add(c1);
      store.add(c2);

      expect(store.count, 2);
      expect(store.calls.first.id, '2');
      expect(store.calls.last.id, '1');
      expect(store.getById('1'), c1);
      expect(store.getById('2'), c2);
    });

    test('enforces maxCalls ring buffer capacity', () {
      final store = CallStore(maxCalls: 3);
      store.add(makeCall('1'));
      store.add(makeCall('2'));
      store.add(makeCall('3'));
      store.add(makeCall('4'));

      expect(store.count, 3);
      expect(store.calls.map((c) => c.id), ['4', '3', '2']);
      expect(store.getById('1'), isNull);
      expect(store.getById('4'), isNotNull);
    });

    test('update modifies existing call', () {
      final store = CallStore(maxCalls: 5);
      final c1 = makeCall('1');
      store.add(c1);

      final updatedC1 = c1.markCompleted(const NetResponse(statusCode: 200));
      store.update(updatedC1);

      expect(store.count, 1);
      expect(store.getById('1')?.isDone, isTrue);
    });

    test('clear removes all calls', () {
      final store = CallStore(maxCalls: 5);
      store.add(makeCall('1'));
      store.add(makeCall('2'));

      store.clear();

      expect(store.count, 0);
      expect(store.calls, isEmpty);
      expect(store.getById('1'), isNull);
    });

    test('emits events on callsStream and notifyListeners', () async {
      final store = CallStore(maxCalls: 5);
      var notifiedCount = 0;
      store.addListener(() => notifiedCount++);

      final streamExpectation = expectLater(
        store.callsStream,
        emitsInOrder([hasLength(1), hasLength(2), hasLength(0)]),
      );

      store.add(makeCall('1'));
      store.add(makeCall('2'));
      store.clear();

      await streamExpectation;
      expect(notifiedCount, 3);
    });
  });
}
