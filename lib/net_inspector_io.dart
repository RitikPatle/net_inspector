/// `dart:io` specific capture APIs for `NetInspector`.
///
/// Import this library on platforms with `dart:io` (Android, iOS, macOS,
/// Windows, Linux) when you need [CapturingHttpClient],
/// `CapturingHttpOverrides` or [NetInspectorIoExtension.capturingHttpClient].
/// The main `package:net_inspector/net_inspector.dart` library exposes no
/// `dart:io` types.
library;

import 'dart:io';

import 'net_inspector.dart';
import 'src/capture/capturing_http_client.dart';

export 'src/capture/capturing_http_client.dart' show CapturingHttpClient;
export 'src/capture/http_overrides_capture.dart' show CapturingHttpOverrides;

/// `dart:io` extension methods for [NetInspector].
extension NetInspectorIoExtension on NetInspector {
  /// Returns a `dart:io` [CapturingHttpClient] wrapper bound to this inspector.
  CapturingHttpClient capturingHttpClient([HttpClient? inner]) {
    return CapturingHttpClient(this, inner);
  }
}
