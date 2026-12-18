import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/body_codec.dart';

/// A interactive collapsible tree view for displaying formatted JSON objects.
class JsonTreeView extends StatefulWidget {
  /// Creates a JSON tree view from raw [text] or decoded [jsonObject].
  const JsonTreeView({
    super.key,
    this.text,
    this.jsonObject,
    this.scrollable = true,
  });

  /// The raw JSON text string.
  final String? text;

  /// The pre-decoded JSON object (Map or List).
  final Object? jsonObject;

  /// Whether the tree scrolls by itself and fills its parent (the default).
  ///
  /// Set to false to place the tree inside a page that already scrolls: it
  /// then takes only the height it needs.
  final bool scrollable;

  @override
  State<JsonTreeView> createState() => _JsonTreeViewState();
}

class _JsonTreeViewState extends State<JsonTreeView> {
  Object? _parsedJson;
  String? _rawString;

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(JsonTreeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.jsonObject != widget.jsonObject) {
      _parse();
    }
  }

  void _parse() {
    if (widget.jsonObject != null) {
      _parsedJson = widget.jsonObject;
      _rawString = BodyCodec.tryFormatJson(jsonEncode(widget.jsonObject));
    } else if (widget.text != null && widget.text!.isNotEmpty) {
      _rawString = BodyCodec.tryFormatJson(widget.text!) ?? widget.text;
      try {
        _parsedJson = jsonDecode(widget.text!);
      } catch (_) {
        _parsedJson = null;
      }
    } else {
      _parsedJson = null;
      _rawString = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_parsedJson == null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: SelectableText(
          _rawString ?? '',
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      );
    }

    final tree = _JsonNodeWidget(
      nodeKey: null,
      value: _parsedJson,
      isLast: true,
    );

    return Column(
      mainAxisSize: widget.scrollable ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy JSON'),
            onPressed: () {
              if (_rawString != null) {
                Clipboard.setData(ClipboardData(text: _rawString!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Copied JSON to clipboard'),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
          ),
        ),
        if (widget.scrollable)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: tree,
            ),
          )
        else
          Padding(padding: const EdgeInsets.all(12), child: tree),
      ],
    );
  }
}

class _JsonNodeWidget extends StatefulWidget {
  const _JsonNodeWidget({
    required this.nodeKey,
    required this.value,
    required this.isLast,
  });

  final String? nodeKey;
  final Object? value;
  final bool isLast;

  @override
  State<_JsonNodeWidget> createState() => _JsonNodeWidgetState();
}

class _JsonNodeWidgetState extends State<_JsonNodeWidget> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final val = widget.value;

    if (val is Map) {
      final entries = val.entries.toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expanded ? Icons.arrow_drop_down : Icons.arrow_right,
                  size: 18,
                ),
                if (widget.nodeKey != null) ...[
                  Text(
                    '"${widget.nodeKey}": ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 13,
                    ),
                  ),
                ],
                Text(
                  '{ ${val.length} }',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(entries.length, (index) {
                  final entry = entries[index];
                  return _JsonNodeWidget(
                    nodeKey: entry.key.toString(),
                    value: entry.value,
                    isLast: index == entries.length - 1,
                  );
                }),
              ),
            ),
        ],
      );
    } else if (val is List) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expanded ? Icons.arrow_drop_down : Icons.arrow_right,
                  size: 18,
                ),
                if (widget.nodeKey != null) ...[
                  Text(
                    '"${widget.nodeKey}": ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 13,
                    ),
                  ),
                ],
                Text(
                  '[ ${val.length} ]',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(val.length, (index) {
                  return _JsonNodeWidget(
                    nodeKey: '[$index]',
                    value: val[index],
                    isLast: index == val.length - 1,
                  );
                }),
              ),
            ),
        ],
      );
    }

    // Primitive value
    String displayValue;
    Color valColor;
    final scheme = Theme.of(context).colorScheme;

    if (val is String) {
      displayValue = '"$val"';
      valColor = scheme.tertiary;
    } else if (val is num) {
      displayValue = '$val';
      valColor = scheme.secondary;
    } else if (val is bool) {
      displayValue = '$val';
      valColor = scheme.primary;
    } else {
      displayValue = 'null';
      valColor = scheme.error;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 18),
          if (widget.nodeKey != null)
            Text(
              '"${widget.nodeKey}": ',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
                fontSize: 13,
              ),
            ),
          Flexible(
            child: SelectableText(
              displayValue + (widget.isLast ? '' : ','),
              style: TextStyle(
                color: valColor,
                fontFamily: 'monospace',
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
