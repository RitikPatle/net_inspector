import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/settings.dart';
import '../../net_inspector.dart';
import '../../triggers/shake_detector.dart';

/// The settings screen allowing runtime changes to inspector features.
class SettingsScreen extends StatefulWidget {
  /// Creates the settings screen.
  const SettingsScreen({required this.inspector, super.key});

  /// The inspector instance being configured.
  final NetInspector inspector;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late InspectorConfig _effectiveConfig;

  /// `null` while checking (the switch stays usable), then true or false.
  bool? _shakeSupported;

  @override
  void initState() {
    super.initState();
    _effectiveConfig = widget.inspector.effectiveConfig;
    ShakeDetector.isSupportedOnThisDevice().then((supported) {
      if (mounted) setState(() => _shakeSupported = supported);
    });
  }

  void _updateSetting({
    bool? capturePaused,
    bool? shakeToOpen,
    bool? showFloatingBubble,
    HeaderVisibility? headerVisibility,
  }) {
    final current = widget.inspector.settings;
    final updated = current.copyWith(
      capturePaused: capturePaused ?? current.capturePaused,
      shakeToOpen: shakeToOpen ?? current.shakeToOpen,
      showFloatingBubble: showFloatingBubble ?? current.showFloatingBubble,
      headerVisibility: headerVisibility ?? current.headerVisibility,
    );

    widget.inspector.updateSettings(updated);
    setState(() {
      _effectiveConfig = widget.inspector.effectiveConfig;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPaused = widget.inspector.settings.capturePaused ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Inspector Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Pause Capture'),
            subtitle: const Text(
              'Temporarily pause recording new network traffic without closing inspector UI',
            ),
            value: isPaused,
            onChanged: (val) => _updateSetting(capturePaused: val),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Shake to Open'),
            subtitle: Text(
              _shakeSupported == false
                  ? 'Not available on this device. Use the bubble.'
                  : 'Open inspector UI by shaking the device',
            ),
            value: _effectiveConfig.shakeToOpen,
            onChanged: _shakeSupported == false
                ? null
                : (val) => _updateSetting(shakeToOpen: val),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Show Floating Bubble'),
            subtitle: const Text('Display draggable floating button over app'),
            value: _effectiveConfig.showFloatingBubble,
            onChanged: (val) => _updateSetting(showFloatingBubble: val),
          ),
          const Divider(),
          ListTile(
            title: const Text('Header Visibility Mode'),
            subtitle: Text(
              _effectiveConfig.headerVisibility.name.toUpperCase(),
            ),
            trailing: DropdownButton<HeaderVisibility>(
              value: _effectiveConfig.headerVisibility,
              onChanged: (mode) {
                if (mode != null) {
                  _updateSetting(headerVisibility: mode);
                }
              },
              items: HeaderVisibility.values.map((mode) {
                return DropdownMenuItem(
                  value: mode,
                  child: Text(mode.name.toUpperCase()),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.redAccent,
              ),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear All Captured Calls'),
              onPressed: () {
                widget.inspector.clear();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cleared all captured calls')),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.restore),
              label: const Text('Reset Settings to Defaults'),
              onPressed: () {
                widget.inspector.updateSettings(const InspectorSettings());
                setState(() {
                  _effectiveConfig = widget.inspector.effectiveConfig;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Reset settings to default')),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
