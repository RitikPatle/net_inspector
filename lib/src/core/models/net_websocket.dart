import 'package:flutter/foundation.dart';

/// Direction of a WebSocket frame.
enum WebSocketFrameDirection {
  /// Frame sent from client to server.
  sent,

  /// Frame received by client from server.
  received,
}

/// A captured WebSocket frame or message.
@immutable
class NetWebSocketFrame {
  /// Creates a captured WebSocket frame.
  const NetWebSocketFrame({
    required this.timestamp,
    required this.direction,
    this.text,
    this.bytes,
  });

  /// Timestamp when the frame was sent or received.
  final DateTime timestamp;

  /// Direction of travel (sent or received).
  final WebSocketFrameDirection direction;

  /// Text payload if frame was text-based.
  final String? text;

  /// Binary payload if frame was binary-based.
  final List<int>? bytes;

  /// Whether this frame contains text data.
  bool get isText => text != null;

  /// Whether this frame contains binary data.
  bool get isBinary => bytes != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetWebSocketFrame &&
          other.timestamp == timestamp &&
          other.direction == direction &&
          other.text == text &&
          listEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hash(
    timestamp,
    direction,
    text,
    bytes == null ? null : Object.hashAll(bytes!),
  );
}
