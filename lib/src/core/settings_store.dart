import 'dart:convert';
import 'dart:io';

import 'settings.dart';

/// Persists runtime [InspectorSettings] to a JSON file in system temporary storage.
class SettingsStore {
  /// Creates a settings store using [directoryPath] or [Directory.systemTemp] by default.
  SettingsStore({this.directoryPath, this.fileName = _defaultFileName});

  static const String _defaultFileName = 'net_inspector_settings.json';

  /// Absolute directory path where settings file is saved.
  final String? directoryPath;

  /// File name of saved settings file.
  final String fileName;

  File get _file {
    final path = directoryPath ?? Directory.systemTemp.path;
    return File('$path/$fileName');
  }

  /// Loads saved [InspectorSettings] from disk.
  ///
  /// Returns empty settings if the file does not exist or fails to parse.
  Future<InspectorSettings> load() async {
    try {
      final file = _file;
      if (!await file.exists()) {
        return const InspectorSettings();
      }

      final content = await file.readAsString();
      if (content.trim().isEmpty) {
        return const InspectorSettings();
      }

      final json = jsonDecode(content);
      if (json is Map<String, dynamic>) {
        return InspectorSettings.fromJson(json);
      }
    } catch (_) {
      // Ignore file reading/parsing failures
    }
    return const InspectorSettings();
  }

  /// Saves [settings] to disk.
  Future<bool> save(InspectorSettings settings) async {
    try {
      final file = _file;
      final json = settings.toJson();
      final content = jsonEncode(json);
      await file.writeAsString(content, flush: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Removes saved settings from disk.
  Future<bool> clear() async {
    try {
      final file = _file;
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
