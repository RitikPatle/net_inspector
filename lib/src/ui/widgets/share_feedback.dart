import 'package:material_ui/material_ui.dart';

import '../../export/system_share.dart';

/// Shows a SnackBar that explains what happened after a share request.
///
/// Nothing is shown when the share sheet opened (the sheet is the feedback).
void showShareOutcome(BuildContext context, ShareOutcome outcome) {
  if (!context.mounted) return;
  final String? message = switch (outcome) {
    ShareOutcome.shared => null,
    ShareOutcome.copied =>
      "Sharing isn't available here, so it was copied to the clipboard",
    ShareOutcome.copiedTooLarge =>
      'Too large to share, so it was copied to the clipboard '
          '(long bodies shortened)',
    ShareOutcome.failed => "Couldn't share or copy",
  };
  if (message == null) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
