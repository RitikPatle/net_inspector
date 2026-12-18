import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  late Directory tempDir;
  late SettingsStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('net_inspector_test_');
    store = SettingsStore(directoryPath: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('SettingsStore', () {
    test('returns empty settings when file does not exist', () async {
      final settings = await store.load();
      expect(settings, const InspectorSettings());
    });

    test('saves and loads settings from file', () async {
      const settings = InspectorSettings(
        enabled: false,
        shakeToOpen: false,
        headerVisibility: HeaderVisibility.hide,
      );

      final saveSuccess = await store.save(settings);
      expect(saveSuccess, isTrue);

      final loaded = await store.load();
      expect(loaded, settings);
    });

    test('clears saved settings file', () async {
      const settings = InspectorSettings(shakeToOpen: false);
      await store.save(settings);

      final clearSuccess = await store.clear();
      expect(clearSuccess, isTrue);

      final loaded = await store.load();
      expect(loaded, const InspectorSettings());
    });
  });
}
