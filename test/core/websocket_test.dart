import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('NetWebSocketFrame Model', () {
    test('creates text frame correctly', () {
      final frame = NetWebSocketFrame(
        timestamp: DateTime.utc(2026, 1, 1),
        direction: WebSocketFrameDirection.received,
        text: '{"event":"ping"}',
      );

      expect(frame.isText, isTrue);
      expect(frame.isBinary, isFalse);
      expect(frame.text, '{"event":"ping"}');
      expect(frame.direction, WebSocketFrameDirection.received);
    });

    test('creates binary frame correctly', () {
      final frame = NetWebSocketFrame(
        timestamp: DateTime.utc(2026, 1, 1),
        direction: WebSocketFrameDirection.sent,
        bytes: const [0x01, 0x02],
      );

      expect(frame.isBinary, isTrue);
      expect(frame.isText, isFalse);
      expect(frame.bytes, const [0x01, 0x02]);
      expect(frame.direction, WebSocketFrameDirection.sent);
    });
  });
}
