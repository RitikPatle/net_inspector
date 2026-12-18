import 'package:flutter/foundation.dart';

import '../net_inspector.dart';

/// Reports an error the inspector caught instead of letting it reach the app.
///
/// The error goes to [NetInspector.onInternalError] (if set) and, in debug
/// builds, to the console. It is never rethrown and never sent to
/// `FlutterError.onError`, so the app's crash reporting does not see it.
void reportInternalError(
  NetInspector inspector,
  String where,
  Object error,
  StackTrace stackTrace,
) {
  try {
    inspector.onInternalError?.call(error, stackTrace);
  } catch (_) {
    // A broken callback must not become the next error.
  }
  if (kDebugMode) {
    debugPrint('net_inspector: ignored an internal error in $where: $error');
  }
}

/// Runs [body]. If it throws, the error is reported with
/// [reportInternalError] and null is returned.
///
/// Every piece of inspector code that runs inside the app's own network
/// calls goes through this, so a bug here can never break the app.
T? runSafely<T>(NetInspector inspector, String where, T Function() body) {
  try {
    return body();
  } catch (error, stackTrace) {
    reportInternalError(inspector, where, error, stackTrace);
    return null;
  }
}
