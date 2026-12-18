import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/redactor.dart';

/// Renders request or response headers following [visibility] settings.
///
/// Each header is a small card-less row with the name above the value, so long
/// values wrap on narrow screens. It does not scroll by itself: place it in a
/// page that scrolls. Long-press a header to copy it.
class HeadersView extends StatelessWidget {
  /// Creates a headers view.
  const HeadersView({
    required this.headers,
    required this.visibility,
    required this.sensitiveHeaders,
    super.key,
  });

  /// The raw HTTP headers map.
  final Map<String, String> headers;

  /// The configured header visibility mode.
  final HeaderVisibility visibility;

  /// Sensitive headers set for masking.
  final Set<String> sensitiveHeaders;

  /// The headers as they are shown (masked or hidden as configured).
  Map<String, String> get displayed => visibility == HeaderVisibility.hide
      ? const {}
      : Redactor.redactHeaders(
          headers: headers,
          visibility: visibility,
          sensitiveHeaders: sensitiveHeaders,
        );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12);

    if (visibility == HeaderVisibility.hide) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Headers are hidden by configuration.',
          style: muted.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    }

    final shown = displayed;
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'No headers captured.',
          style: muted.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    }

    final entries = shown.entries.toList();
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              indent: 16,
              endIndent: 16,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          _HeaderRow(name: entries[i].key, value: entries[i].value),
        ],
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.name, required this.value});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: '$name: $value'));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Copied "$name" to clipboard'),
            duration: const Duration(seconds: 1),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 2),
            SelectableText(
              value,
              style: TextStyle(
                fontSize: 13,
                fontFamily: 'monospace',
                color: value == InspectorConfig.mask
                    ? Colors.orange
                    : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
