import 'package:material_ui/material_ui.dart';

import '../../core/models/net_call.dart';

/// A rounded chip showing the HTTP status code (or PENDING / FAILED), coloured
/// by result: green 2xx, blue 3xx, orange 4xx, and the theme's error colour for 5xx and failures.
/// Shades adapt to light and dark mode.
class StatusChip extends StatelessWidget {
  /// Creates a status chip for [call].
  const StatusChip({required this.call, super.key});

  /// The call whose status is displayed.
  final NetCall call;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Darker shades on light backgrounds keep the text readable.
    Color shade(MaterialColor c) => dark ? c.shade300 : c.shade800;
    final error = Theme.of(context).colorScheme.error;
    String label;
    Color color;

    if (call.isPending) {
      label = 'PENDING';
      color = shade(Colors.amber);
    } else if (call.isFailed || call.response == null) {
      label = 'FAILED';
      color = error;
    } else {
      final code = call.response!.statusCode;
      label = '$code';
      if (code >= 200 && code < 300) {
        color = shade(Colors.green);
      } else if (code >= 300 && code < 400) {
        color = shade(Colors.blue);
      } else if (code >= 400 && code < 500) {
        color = shade(Colors.orange);
      } else {
        color = error;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
