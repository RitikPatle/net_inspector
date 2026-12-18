import 'dart:io';

import '../net_inspector.dart';
import 'capturing_http_client.dart';

/// An [HttpOverrides] implementation that wraps `dart:io` [HttpClient] instances
/// to capture all HTTP traffic for [NetInspector].
class CapturingHttpOverrides extends HttpOverrides {
  /// Creates HTTP overrides for [inspector].
  CapturingHttpOverrides(this.inspector);

  /// The inspector instance receiving captured calls.
  final NetInspector inspector;

  /// Whether global [HttpOverrides.current] is currently installed as [CapturingHttpOverrides].
  static bool get isInstalled =>
      HttpOverrides.current is CapturingHttpOverrides;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    return CapturingHttpClient(inspector, client);
  }

  /// Installs [CapturingHttpOverrides] as the global [HttpOverrides.global].
  static void install(NetInspector inspector) {
    HttpOverrides.global = CapturingHttpOverrides(inspector);
  }

  /// Removes the global [HttpOverrides.global] hook.
  static void uninstall() {
    HttpOverrides.global = null;
  }
}
