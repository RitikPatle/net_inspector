import 'package:flutter/foundation.dart';

import 'net_error.dart';
import 'net_request.dart';
import 'net_response.dart';

/// Lifecycle state of a captured network call.
enum NetCallState {
  /// Request initiated, waiting for response or error.
  pending,

  /// Request completed with a response.
  done,

  /// Request failed with an error.
  failed,
}

/// A captured HTTP request-response cycle.
@immutable
class NetCall {
  /// Creates a captured network call.
  const NetCall({
    required this.id,
    required this.requestTime,
    required this.request,
    this.state = NetCallState.pending,
    this.duration,
    this.response,
    this.error,
  });

  /// Unique identifier for this call.
  final String id;

  /// Timestamp when the request was initiated.
  final DateTime requestTime;

  /// The request details.
  final NetRequest request;

  /// The current state of the call.
  final NetCallState state;

  /// Time taken to complete or fail the request, if finished.
  final Duration? duration;

  /// The response details, if finished successfully.
  final NetResponse? response;

  /// The error details, if failed.
  final NetError? error;

  /// Whether the call is still pending.
  bool get isPending => state == NetCallState.pending;

  /// Whether the call finished successfully.
  bool get isDone => state == NetCallState.done;

  /// Whether the call failed.
  bool get isFailed => state == NetCallState.failed;

  /// Creates a copy of this call marked as completed with [response].
  NetCall markCompleted(NetResponse response, {Duration? duration}) {
    final finishTime = DateTime.now();
    final calculatedDuration = duration ?? finishTime.difference(requestTime);
    return copyWith(
      state: NetCallState.done,
      response: response,
      duration: calculatedDuration,
    );
  }

  /// Creates a copy of this call marked as failed with [error].
  NetCall markFailed(NetError error, {Duration? duration}) {
    final finishTime = DateTime.now();
    final calculatedDuration = duration ?? finishTime.difference(requestTime);
    return copyWith(
      state: NetCallState.failed,
      error: error,
      duration: calculatedDuration,
    );
  }

  /// Returns a copy of this call with overridden fields.
  NetCall copyWith({
    String? id,
    DateTime? requestTime,
    NetRequest? request,
    NetCallState? state,
    Duration? duration,
    NetResponse? response,
    NetError? error,
  }) {
    return NetCall(
      id: id ?? this.id,
      requestTime: requestTime ?? this.requestTime,
      request: request ?? this.request,
      state: state ?? this.state,
      duration: duration ?? this.duration,
      response: response ?? this.response,
      error: error ?? this.error,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetCall &&
          other.id == id &&
          other.requestTime == requestTime &&
          other.request == request &&
          other.state == state &&
          other.duration == duration &&
          other.response == response &&
          other.error == error;

  @override
  int get hashCode =>
      Object.hash(id, requestTime, request, state, duration, response, error);
}
