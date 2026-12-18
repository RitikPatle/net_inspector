import 'package:flutter/services.dart';

/// Outcome of attempting a system share operation.
enum ShareOutcome {
  /// The share sheet was successfully presented.
  shared,

  /// The text was copied to clipboard because sharing was unavailable or failed.
  copied,

  /// The text was too large to share, so it was copied to the clipboard
  /// (with long bodies shortened, if that was possible).
  copiedTooLarge,

  /// The share and copy attempts both failed.
  failed,
}

/// Helper service for sharing text via system share sheet or clipboard fallback.
final class SystemShare {
  const SystemShare._();

  /// Maximum characters sent to system share sheet (caps at ~200k chars).
  static const int maxShareChars = 200000;

  /// Internal platform channel method name for sharing text.
  static const String shareMethod = 'Share.invoke';

  /// Shares [text] with system share sheet, falling back to clipboard if needed.
  static Future<ShareOutcome> shareText(String text) async {
    if (text.length <= maxShareChars) {
      try {
        await SystemChannels.platform.invokeMethod<void>(shareMethod, text);
        return ShareOutcome.shared;
      } on MissingPluginException {
        // Fallback to clipboard
      } on PlatformException {
        // Fallback to clipboard
      } catch (_) {
        // Fallback to clipboard
      }
    }

    try {
      await Clipboard.setData(ClipboardData(text: text));
      return ShareOutcome.copied;
    } catch (_) {
      return ShareOutcome.failed;
    }
  }
}
