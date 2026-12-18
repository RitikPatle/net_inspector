import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/call_stats.dart';
import '../../core/models/net_call.dart';
import '../../export/share.dart';
import '../../net_inspector.dart';
import '../widgets/share_feedback.dart';
import '../widgets/status_chip.dart';
import 'call_detail_screen.dart';
import 'settings_screen.dart';

/// Main screen listing captured network calls with real-time updates, search, and filtering.
class CallsScreen extends StatefulWidget {
  /// Creates the calls list screen for [inspector].
  const CallsScreen({required this.inspector, super.key});

  /// The active inspector instance.
  final NetInspector inspector;

  @override
  State<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends State<CallsScreen> {
  String _searchQuery = '';
  String _selectedMethod = 'ALL';
  String _selectedStatusFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final isPaused = widget.inspector.settings.capturePaused ?? false;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close inspector',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              widget.inspector.close();
            }
          },
        ),
        title: const Text('Network Calls'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Export visible calls',
            onSelected: (value) async {
              final visibleCalls = _applyFilters(widget.inspector.currentCalls);
              if (visibleCalls.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No calls to export')),
                );
                return;
              }
              if (value == 'export_har') {
                final outcome = await InspectorShare.shareCallsAsHar(
                  visibleCalls,
                  config: widget.inspector.effectiveConfig,
                );
                if (context.mounted) {
                  showShareOutcome(context, outcome);
                }
              } else if (value == 'export_text') {
                final outcome = await InspectorShare.shareCallsAsText(
                  visibleCalls,
                  config: widget.inspector.effectiveConfig,
                );
                if (context.mounted) {
                  showShareOutcome(context, outcome);
                }
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'export_har',
                child: Text('Export Visible Calls (HAR 1.2)'),
              ),
              PopupMenuItem(
                value: 'export_text',
                child: Text('Export Summary (Text)'),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear calls',
            onPressed: () {
              widget.inspector.clear();
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(inspector: widget.inspector),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<NetCall>>(
        stream: widget.inspector.calls,
        initialData: widget.inspector.currentCalls,
        builder: (context, snapshot) {
          final allCalls = snapshot.data ?? [];
          final filtered = _applyFilters(allCalls);

          return Column(
            children: [
              if (isPaused) _buildPausedBanner(),
              _buildSearchAndFilters(context, allCalls),
              Expanded(
                child: filtered.isEmpty
                    ? _buildEmpty(context)
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) =>
                            _buildCallTile(context, filtered[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPausedBanner() {
    return Container(
      width: double.infinity,
      color: Colors.amber.shade800,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: const Row(
        children: [
          Icon(Icons.pause_circle_filled, color: Colors.white, size: 16),
          SizedBox(width: 8),
          Text(
            'Traffic capture is currently paused',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 40, color: muted),
          const SizedBox(height: 8),
          Text('No matching network calls', style: TextStyle(color: muted)),
        ],
      ),
    );
  }

  static const _methods = ['ALL', 'GET', 'POST', 'PUT', 'DELETE', 'PATCH'];

  Widget _buildSearchAndFilters(BuildContext context, List<NetCall> allCalls) {
    final scheme = Theme.of(context).colorScheme;
    final stats = CallStats.of(allCalls);
    int countWhere(bool Function(NetCall c) test) =>
        allCalls.where((c) => !c.isPending && test(c)).length;
    int code(NetCall c) => c.response?.statusCode ?? 0;

    final statusFilters = <(String, String, int, Color)>[
      ('ALL', 'All', allCalls.length, scheme.primary),
      (
        '2xx',
        '2xx',
        countWhere((c) => code(c) >= 200 && code(c) < 300),
        Colors.green,
      ),
      (
        '3xx',
        '3xx',
        countWhere((c) => code(c) >= 300 && code(c) < 400),
        Colors.blue,
      ),
      (
        '4xx',
        '4xx',
        countWhere((c) => code(c) >= 400 && code(c) < 500),
        Colors.orange,
      ),
      (
        '5xx',
        '5xx',
        countWhere((c) => code(c) >= 500 && code(c) < 600),
        Colors.red,
      ),
      ('ERRORS', 'Errors', stats.failed, Colors.red),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search URL, headers, body, status...',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (val) {
              setState(() {
                _searchQuery = val.trim().toLowerCase();
              });
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (value, label, count, color) in statusFilters)
                  _filterChip(
                    label: count > 0 || value == 'ALL'
                        ? '$label $count'
                        : label,
                    color: color,
                    selected: _selectedStatusFilter == value,
                    onSelected: () =>
                        setState(() => _selectedStatusFilter = value),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final method in _methods)
                  _filterChip(
                    label: method == 'ALL' ? 'Any method' : method,
                    color: scheme.secondary,
                    selected: _selectedMethod == method,
                    onSelected: () => setState(() => _selectedMethod = method),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required Color color,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : color,
        ),
        selectedColor: color,
        backgroundColor: color.withValues(alpha: 0.10),
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildCallTile(BuildContext context, NetCall call) {
    final scheme = Theme.of(context).colorScheme;
    final durationMs = call.duration?.inMilliseconds ?? 0;
    final size = call.response?.size ?? call.response?.body?.length ?? 0;
    final timelineFactor = (durationMs / 2000.0).clamp(0.08, 1.0);
    final isFailed = CallStats.classify(call) == CallResult.failed;
    final method = call.request.isGraphQL
        ? 'GRAPHQL'
        : call.request.method.toUpperCase();
    final secondary = call.request.isGraphQL
        ? '${call.request.graphqlOperationName} • ${call.request.uri.host}'
        : call.request.uri.host;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    CallDetailScreen(call: call, inspector: widget.inspector),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                StatusChip(call: call),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        call.request.uri.path.isEmpty
                            ? '/'
                            : call.request.uri.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            method,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              secondary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${durationMs}ms',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 3,
                      width: 50 * timelineFactor,
                      decoration: BoxDecoration(
                        color: isFailed ? Colors.red : scheme.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    if (size > 0) ...[
                      const SizedBox(height: 3),
                      Text(
                        _formatSize(size),
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<NetCall> _applyFilters(List<NetCall> calls) {
    return calls.where((c) {
      if (_selectedMethod != 'ALL' &&
          c.request.method.toUpperCase() != _selectedMethod) {
        return false;
      }

      if (_selectedStatusFilter != 'ALL') {
        if (_selectedStatusFilter == 'ERRORS') {
          if (!c.isFailed &&
              !(c.response != null && c.response!.statusCode >= 400)) {
            return false;
          }
        } else if (c.response != null) {
          final code = c.response!.statusCode;
          if (_selectedStatusFilter == '2xx' && (code < 200 || code >= 300)) {
            return false;
          }
          if (_selectedStatusFilter == '3xx' && (code < 300 || code >= 400)) {
            return false;
          }
          if (_selectedStatusFilter == '4xx' && (code < 400 || code >= 500)) {
            return false;
          }
          if (_selectedStatusFilter == '5xx' && (code < 500 || code >= 600)) {
            return false;
          }
        } else {
          return false;
        }
      }

      if (_searchQuery.isNotEmpty) {
        final uriStr = c.request.uri.toString().toLowerCase();
        final methodStr = c.request.method.toLowerCase();
        final statusStr = c.response?.statusCode.toString() ?? '';
        final opStr = c.request.graphqlOperationName?.toLowerCase() ?? '';

        if (uriStr.contains(_searchQuery) ||
            methodStr.contains(_searchQuery) ||
            statusStr.contains(_searchQuery) ||
            opStr.contains(_searchQuery)) {
          return true;
        }

        // Check Request Headers
        for (final entry in c.request.headers.entries) {
          if (entry.key.toLowerCase().contains(_searchQuery) ||
              entry.value.toLowerCase().contains(_searchQuery)) {
            return true;
          }
        }

        // Check Response Headers
        if (c.response != null) {
          for (final entry in c.response!.headers.entries) {
            if (entry.key.toLowerCase().contains(_searchQuery) ||
                entry.value.toLowerCase().contains(_searchQuery)) {
              return true;
            }
          }
        }

        // Check Request Body
        if (c.request.body != null) {
          try {
            final reqStr = utf8.decode(c.request.body!, allowMalformed: true);
            if (reqStr.toLowerCase().contains(_searchQuery)) {
              return true;
            }
          } catch (_) {}
        }

        // Check Response Body
        if (c.response?.body != null) {
          try {
            final resStr = utf8.decode(c.response!.body!, allowMalformed: true);
            if (resStr.toLowerCase().contains(_searchQuery)) {
              return true;
            }
          } catch (_) {}
        }

        // Check Error details
        if (c.error != null) {
          if (c.error!.message.toLowerCase().contains(_searchQuery) ||
              (c.error!.error?.toString().toLowerCase().contains(
                    _searchQuery,
                  ) ??
                  false)) {
            return true;
          }
        }

        return false;
      }

      return true;
    }).toList();
  }
}
