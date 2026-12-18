import 'package:flutter/foundation.dart';

/// An error captured during network request execution.
@immutable
class NetError {
  /// Creates a captured error.
  const NetError({required this.message, this.error, this.stackTrace});

  /// A human-readable description of the error.
  final String message;

  /// The underlying error object, if available.
  final Object? error;

  /// The stack trace associated with the error, if available.
  final StackTrace? stackTrace;

  /// Returns a copy of this error with overridden fields.
  NetError copyWith({String? message, Object? error, StackTrace? stackTrace}) {
    return NetError(
      message: message ?? this.message,
      error: error ?? this.error,
      stackTrace: stackTrace ?? this.stackTrace,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetError &&
          other.message == message &&
          other.error == error &&
          other.stackTrace == stackTrace;

  @override
  int get hashCode => Object.hash(message, error, stackTrace);
}
