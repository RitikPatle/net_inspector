import '../core/config.dart';
import '../core/models/net_call.dart';
import 'curl_exporter.dart';
import 'har_exporter.dart';
import 'system_share.dart';
import 'text_exporter.dart';

/// Utility methods for exporting and sharing captured network calls.
///
/// Sharing uses the system share sheet (the same one Flutter's own text
/// selection "Share" button opens). If that isn't available, or the text is
/// too large to share, the text is copied to the clipboard instead. These
/// methods never throw; check the returned [ShareOutcome].
class InspectorShare {
  /// Body length kept per request or response when an export is too large.
  static const int shortenedBodyChars = 2000;

  /// Shares arbitrary text content via system share sheet or clipboard fallback.
  ///
  /// [subject] is accepted for compatibility but ignored: the system share
  /// method has no subject, so email apps won't get a pre-filled subject line.
  static Future<ShareOutcome> shareText(String text, {String? subject}) async {
    return SystemShare.shareText(text);
  }

  /// Builds an export with [build] and shares it.
  ///
  /// [build] is called with `null` first. If the result is larger than the
  /// share limit, it is built again with long bodies shortened. If it is still
  /// too large, it is copied instead of shared.
  static Future<ShareOutcome> _shareBuilt(
    String Function(int? maxBodyChars) build,
  ) async {
    try {
      var text = build(null);
      final tooLarge = text.length > SystemShare.maxShareChars;
      if (tooLarge) text = build(shortenedBodyChars);
      final outcome = await shareText(text);
      if (outcome == ShareOutcome.copied &&
          (tooLarge || text.length > SystemShare.maxShareChars)) {
        return ShareOutcome.copiedTooLarge;
      }
      return outcome;
    } catch (_) {
      // An export bug must show "failed", never crash the app.
      return ShareOutcome.failed;
    }
  }

  /// Exports [call] as a cURL command and shares or copies to clipboard.
  static Future<ShareOutcome> shareCallAsCurl(
    NetCall call, {
    required InspectorConfig config,
    bool includeSecrets = false,
  }) {
    return _shareBuilt(
      (max) => CurlExporter.export(
        call,
        config: config,
        includeSecrets: includeSecrets,
        maxBodyChars: max,
      ),
    );
  }

  /// Exports [calls] as a HAR 1.2 document and shares or copies to clipboard.
  static Future<ShareOutcome> shareCallsAsHar(
    List<NetCall> calls, {
    required InspectorConfig config,
    bool includeSecrets = false,
  }) {
    return _shareBuilt(
      (max) => HarExporter.export(
        calls,
        config: config,
        includeSecrets: includeSecrets,
        maxBodyChars: max,
      ),
    );
  }

  /// Exports [call] as plain text and shares or copies to clipboard.
  static Future<ShareOutcome> shareCallAsText(
    NetCall call, {
    required InspectorConfig config,
    bool includeSecrets = false,
  }) {
    return _shareBuilt(
      (max) => TextExporter.export(
        call,
        config: config,
        includeSecrets: includeSecrets,
        maxBodyChars: max,
      ),
    );
  }

  /// Exports [calls] as one plain-text summary and shares or copies it.
  static Future<ShareOutcome> shareCallsAsText(
    List<NetCall> calls, {
    required InspectorConfig config,
    bool includeSecrets = false,
  }) {
    return _shareBuilt(
      (max) => TextExporter.exportSummary(
        calls,
        config: config,
        includeSecrets: includeSecrets,
        maxBodyChars: max,
      ),
    );
  }
}
