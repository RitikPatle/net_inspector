import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/body_codec.dart';
import '../../core/config.dart';
import '../../core/models/net_call.dart';
import '../../core/redactor.dart';
import '../../core/replayer.dart';
import '../../export/curl_exporter.dart';
import '../../export/share.dart';
import '../../net_inspector.dart';
import '../widgets/body_section.dart';
import '../widgets/detail_section.dart';
import '../widgets/headers_view.dart';
import '../widgets/share_feedback.dart';
import '../widgets/status_chip.dart';

/// Screen detailing the request, response, timing, and error of a captured [NetCall].
class CallDetailScreen extends StatelessWidget {
  /// Creates a call detail screen.
  const CallDetailScreen({
    required this.call,
    required this.inspector,
    super.key,
  });

  /// The captured network call.
  final NetCall call;

  /// The active inspector instance.
  final NetInspector inspector;

  @override
  Widget build(BuildContext context) {
    final effectiveConfig = inspector.effectiveConfig;

    return DefaultTabController(
      length: call.isFailed ? 4 : 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${call.request.method} ${call.request.uri.path}',
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.replay),
              tooltip: 'Replay Request',
              onPressed: () async {
                try {
                  await CallReplayer.replay(call, inspector: inspector);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Replayed request successfully'),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Replay failed: $e')),
                    );
                  }
                }
              },
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Export / Share',
              onSelected: (value) async {
                if (value == 'curl') {
                  final curl = CurlExporter.export(
                    call,
                    config: effectiveConfig,
                  );
                  await Clipboard.setData(ClipboardData(text: curl));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied cURL to clipboard')),
                    );
                  }
                } else if (value == 'share_curl') {
                  final outcome = await InspectorShare.shareCallAsCurl(
                    call,
                    config: effectiveConfig,
                  );
                  if (context.mounted) {
                    showShareOutcome(context, outcome);
                  }
                } else if (value == 'share_har') {
                  final outcome = await InspectorShare.shareCallsAsHar([
                    call,
                  ], config: effectiveConfig);
                  if (context.mounted) {
                    showShareOutcome(context, outcome);
                  }
                } else if (value == 'share_text') {
                  final outcome = await InspectorShare.shareCallAsText(
                    call,
                    config: effectiveConfig,
                  );
                  if (context.mounted) {
                    showShareOutcome(context, outcome);
                  }
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'curl', child: Text('Copy cURL Command')),
                PopupMenuItem(
                  value: 'share_curl',
                  child: Text('Share cURL Command'),
                ),
                PopupMenuItem(value: 'share_har', child: Text('Share HAR 1.2')),
                PopupMenuItem(
                  value: 'share_text',
                  child: Text('Share Plain Text Summary'),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Overview'),
              const Tab(text: 'Request'),
              const Tab(text: 'Response'),
              if (call.isFailed) const Tab(text: 'Error'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildOverviewTab(context),
            _buildRequestTab(context, effectiveConfig),
            _buildResponseTab(context, effectiveConfig),
            if (call.isFailed) _buildErrorTab(context),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(BuildContext context) {
    final durationMs = call.duration?.inMilliseconds ?? 0;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        DetailSection(
          title: 'Summary',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusChip(call: call),
                    const SizedBox(width: 12),
                    Text(
                      call.request.method,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${durationMs}ms',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SelectableText(
                  call.request.uri.toString(),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        DetailSection(
          title: 'Details',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                _buildInfoRow(
                  context,
                  'Request Time',
                  call.requestTime.toIso8601String(),
                ),
                _buildInfoRow(context, 'Host', call.request.uri.host),
                _buildInfoRow(context, 'Path', call.request.uri.path),
                if (call.request.isGraphQL)
                  _buildInfoRow(
                    context,
                    'GraphQL Operation',
                    call.request.graphqlOperationName!,
                  ),
                if (call.response != null) ...[
                  _buildInfoRow(
                    context,
                    'Status Code',
                    '${call.response!.statusCode}',
                  ),
                  if (call.response!.statusMessage != null)
                    _buildInfoRow(
                      context,
                      'Status Message',
                      call.response!.statusMessage!,
                    ),
                  _buildInfoRow(
                    context,
                    'Response Size',
                    '${call.response!.size ?? call.response!.body?.length ?? 0} bytes',
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Headers first, then the body, all in one scrolling page.
  Widget _buildMessagePage(
    BuildContext context, {
    required String headersTitle,
    required String bodyTitle,
    required Map<String, String> headers,
    required List<int>? rawBody,
    required InspectorConfig config,
  }) {
    var bodyBytes = rawBody;
    if (config.headerVisibility == HeaderVisibility.mask ||
        config.headerVisibility == HeaderVisibility.hide) {
      bodyBytes = Redactor.redactBody(
        bodyBytes: bodyBytes,
        redactKeys: config.redactBodyKeys,
      );
    }
    final decoded = BodyCodec.decode(
      rawBytes: bodyBytes,
      maxBodyBytes: config.maxBodyBytes,
      headers: headers,
    );
    final headersView = HeadersView(
      headers: headers,
      visibility: config.headerVisibility,
      sensitiveHeaders: config.sensitiveHeaders,
    );
    final shown = headersView.displayed;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        DetailSection(
          title: headersTitle,
          badge: shown.isEmpty ? null : '${shown.length}',
          trailing: shown.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: 'Copy all headers',
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: shown.entries
                            .map((e) => '${e.key}: ${e.value}')
                            .join('\n'),
                      ),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied headers to clipboard'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
          child: headersView,
        ),
        BodySection(title: bodyTitle, body: decoded),
      ],
    );
  }

  Widget _buildRequestTab(BuildContext context, InspectorConfig config) {
    return _buildMessagePage(
      context,
      headersTitle: 'Request Headers',
      bodyTitle: 'Request Body',
      headers: call.request.headers,
      rawBody: call.request.body,
      config: config,
    );
  }

  Widget _buildResponseTab(BuildContext context, InspectorConfig config) {
    final response = call.response;
    if (response == null) {
      return Center(
        child: Text(
          'No response available',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return _buildMessagePage(
      context,
      headersTitle: 'Response Headers',
      bodyTitle: 'Response Body',
      headers: response.headers,
      rawBody: response.body,
      config: config,
    );
  }

  Widget _buildErrorTab(BuildContext context) {
    final err = call.error;
    if (err == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Error Message',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.redAccent,
          ),
        ),
        const SizedBox(height: 4),
        SelectableText(err.message, style: const TextStyle(fontSize: 14)),
        if (err.error != null) ...[
          const SizedBox(height: 16),
          const Text(
            'Underlying Error Object',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          SelectableText(
            err.error.toString(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ],
        if (err.stackTrace != null) ...[
          const SizedBox(height: 16),
          const Text(
            'Stack Trace',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          SelectableText(
            err.stackTrace.toString(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
          Expanded(
            child: SelectableText(value, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
