import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/body_codec.dart';
import 'detail_section.dart';
import 'json_tree_view.dart';

/// Shows a decoded request or response body as one card: a JSON tree, an
/// image, text or "binary". It does not scroll by itself.
class BodySection extends StatelessWidget {
  /// Creates a body card titled [title].
  const BodySection({required this.title, required this.body, super.key});

  /// The card title, for example "Request Body".
  final String title;

  /// The decoded body.
  final DecodedBody body;

  @override
  Widget build(BuildContext context) {
    final text = body.text;
    final hasText = text != null && text.isNotEmpty;
    final isImage = body.type == BodyType.image && body.bytes.isNotEmpty;

    final String? badge;
    if (isImage) {
      badge = 'IMAGE';
    } else if (body.isJson) {
      badge = 'JSON';
    } else if (hasText) {
      badge = 'TEXT';
    } else if (body.rawLength > 0) {
      badge = 'BINARY';
    } else {
      badge = null;
    }

    return DetailSection(
      title: title,
      badge: badge,
      trailing: hasText && !body.isJson
          ? IconButton(
              icon: const Icon(Icons.copy, size: 18),
              tooltip: 'Copy body',
              onPressed: () => Clipboard.setData(ClipboardData(text: text)),
            )
          : null,
      child: _content(context, text, hasText, isImage),
    );
  }

  Widget _content(
    BuildContext context,
    String? text,
    bool hasText,
    bool isImage,
  ) {
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 12,
      fontStyle: FontStyle.italic,
    );

    if (isImage) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: Image.memory(Uint8List.fromList(body.bytes)),
        ),
      );
    }
    if (body.isJson) {
      return JsonTreeView(text: text, scrollable: false);
    }
    if (hasText) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: SelectableText(
          text!,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Text(
        body.rawLength > 0
            ? '[Binary Data: ${body.rawLength} bytes]'
            : 'No body',
        style: muted,
      ),
    );
  }
}
