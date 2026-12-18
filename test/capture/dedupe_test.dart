import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('NetInspectorDedupe', () {
    test('generates unique non-empty IDs', () {
      final id1 = NetInspectorDedupe.generateId();
      final id2 = NetInspectorDedupe.generateId();

      expect(id1, isNotEmpty);
      expect(id2, isNotEmpty);
      expect(id1, isNot(equals(id2)));
    });

    test('detects marker header case-insensitively', () {
      final headers = {'X-Net-Inspector-Id': '123_45'};
      expect(NetInspectorDedupe.hasMarker(headers), isTrue);
      expect(NetInspectorDedupe.getMarkerId(headers), '123_45');

      final headers2 = {'authorization': 'Bearer token'};
      expect(NetInspectorDedupe.hasMarker(headers2), isFalse);
      expect(NetInspectorDedupe.getMarkerId(headers2), isNull);
    });
  });
}
