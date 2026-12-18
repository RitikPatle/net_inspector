import 'package:material_ui/material_ui.dart';

import '../core/call_stats.dart';
import '../core/models/net_call.dart';
import '../net_inspector.dart';

/// Floating draggable pill that shows how the calls are going (bug icon,
/// passed in green, unusual in yellow, failed in red) and opens the inspector
/// on tap.
class InspectorBubble extends StatefulWidget {
  /// Creates a floating bubble.
  const InspectorBubble({
    required this.inspector,
    required this.onTap,
    super.key,
  });

  /// The active inspector instance.
  final NetInspector inspector;

  /// Callback executed when the bubble is tapped.
  final VoidCallback onTap;

  @override
  State<InspectorBubble> createState() => _InspectorBubbleState();
}

class _InspectorBubbleState extends State<InspectorBubble> {
  static const _passedColor = Color(0xFF4CAF50);
  static const _unusualColor = Color(0xFFFFC107);
  static const _failedColor = Color(0xFFEF5350);
  static const _pendingColor = Color(0xFF90A4AE);

  Offset _position = const Offset(16, 160);
  final GlobalKey _pillKey = GlobalKey();

  double get _pillWidth => _pillKey.currentContext?.size?.width ?? 150;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;

    return Positioned(
      left: _position.dx,
      top: _position.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            final maxX = (screen.width - _pillWidth - 8).clamp(8.0, 10000.0);
            final maxY = (screen.height - media.padding.bottom - 72).clamp(
              media.padding.top + 8,
              10000.0,
            );
            _position = Offset(
              (_position.dx + details.delta.dx).clamp(8.0, maxX),
              (_position.dy + details.delta.dy).clamp(
                media.padding.top + 8,
                maxY,
              ),
            );
          });
        },
        onPanEnd: (_) {
          final snapX = _position.dx + _pillWidth / 2 < screen.width / 2
              ? 12.0
              : (screen.width - _pillWidth - 12).clamp(12.0, 10000.0);
          setState(() => _position = Offset(snapX, _position.dy));
        },
        onTap: widget.onTap,
        child: StreamBuilder<List<NetCall>>(
          stream: widget.inspector.calls,
          initialData: widget.inspector.currentCalls,
          builder: (context, snapshot) {
            final stats = CallStats.of(snapshot.data ?? const []);
            return Semantics(
              button: true,
              excludeSemantics: true,
              label:
                  'Network inspector: ${stats.passed} passed, '
                  '${stats.unusual} unusual, ${stats.failed} failed',
              child: _buildPill(stats),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPill(CallStats stats) {
    return Container(
      key: _pillKey,
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Color(0xFF2962FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bug_report, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 10),
          _segment(Icons.check_circle, stats.passed, _passedColor),
          _divider(),
          _segment(Icons.warning_amber_rounded, stats.unusual, _unusualColor),
          _divider(),
          _segment(Icons.cancel, stats.failed, _failedColor),
          if (stats.pending > 0) ...[
            _divider(),
            _segment(Icons.hourglass_top, stats.pending, _pendingColor),
          ],
        ],
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 14,
    margin: const EdgeInsets.symmetric(horizontal: 8),
    color: const Color(0x33FFFFFF),
  );

  Widget _segment(IconData icon, int count, Color color) {
    final active = count > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: active ? color : const Color(0x66FFFFFF)),
        const SizedBox(width: 4),
        Text(
          '$count',
          style: TextStyle(
            color: active ? color : const Color(0x66FFFFFF),
            fontSize: 13,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}
