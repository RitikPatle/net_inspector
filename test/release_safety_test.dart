import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';
import 'package:net_inspector/net_inspector_io.dart';

void main() {
  group('Release Safety & Verify CLI', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'net_inspector_verify_test_',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('verify CLI passes on clean directory', () async {
      final cleanFile = File('${tempDir.path}/main.dart');
      await cleanFile.writeAsString("void main() { print('hello'); }");

      final result = Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        tempDir.path,
      ]);

      expect(result.exitCode, 0);
      expect(result.stdout.toString(), contains('release check passed'));
    });

    test(
      'verify CLI fails when package:net_inspector is imported under lib/',
      () async {
        final badFile = File('${tempDir.path}/bad_feature.dart');
        await badFile.writeAsString(
          "import 'package:net_inspector/net_inspector.dart';\nvoid foo() {}",
        );

        final result = Process.runSync('dart', [
          'run',
          'bin/verify.dart',
          tempDir.path,
        ]);

        expect(result.exitCode, 1);
        expect(result.stderr.toString(), contains('RELEASE SAFETY VIOLATION'));
      },
    );

    test('verify CLI skips only the files passed with --allow', () async {
      const import = "import 'package:net_inspector/net_inspector.dart';\n";
      final devTools = File('${tempDir.path}/dev_tools/http_inspector.dart');
      await devTools.create(recursive: true);
      await devTools.writeAsString(import);

      final allowed = Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        tempDir.path,
        '--allow',
        devTools.path,
      ]);
      expect(allowed.exitCode, 0);
      expect(allowed.stdout.toString(), contains('allowed (not checked)'));

      final equalsForm = Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        tempDir.path,
        '--allow=${devTools.path}',
      ]);
      expect(equalsForm.exitCode, 0);

      await File('${tempDir.path}/feature.dart').writeAsString(import);
      final leaked = Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        tempDir.path,
        '--allow',
        devTools.path,
      ]);
      expect(leaked.exitCode, 1);
      expect(leaked.stderr.toString(), contains('feature.dart'));
      expect(leaked.stderr.toString(), isNot(contains('http_inspector.dart')));
    });

    test('verify CLI rejects --allow without a file', () {
      final result = Process.runSync('dart', [
        'run',
        'bin/verify.dart',
        tempDir.path,
        '--allow',
      ]);
      expect(result.exitCode, 64);
    });

    test('NetInspector isActive is false when config.enabled is false', () {
      final inspector = NetInspector(
        config: const InspectorConfig(enabled: false),
      );

      expect(inspector.isActive, isFalse);

      final req = NetRequest(
        method: 'GET',
        uri: Uri.parse('https://example.com'),
      );
      inspector.addCall(
        NetCall(id: '1', requestTime: DateTime.now(), request: req),
      );

      expect(inspector.currentCalls, isEmpty);
    });
  });

  group('release mode and allowInRelease', () {
    NetCall call() => NetCall(
      id: '1',
      requestTime: DateTime(2026),
      request: NetRequest(method: 'GET', uri: Uri.parse('https://x.test/a')),
    );

    test('release build, default: everything is a no-op', () {
      final inspector = NetInspector(debugIsRelease: true);
      expect(inspector.isActive, isFalse);
      expect(inspector.isCapturing, isFalse);
      inspector.addCall(call());
      expect(inspector.currentCalls, isEmpty);
      inspector.captureAllHttp();
      expect(CapturingHttpOverrides.isInstalled, isFalse);
      const app = SizedBox();
      expect(inspector.wrap(app), same(app));
    });

    test('release build with allowInRelease: the inspector works', () {
      final inspector = NetInspector(
        debugIsRelease: true,
        allowInRelease: true,
      );
      expect(inspector.isActive, isTrue);
      expect(inspector.isCapturing, isTrue);
      inspector.addCall(call());
      expect(inspector.currentCalls, hasLength(1));
      const app = SizedBox();
      expect(inspector.wrap(app), isNot(same(app)));
    });

    test('allowInRelease still honours config.enabled: false', () {
      final inspector = NetInspector(
        config: const InspectorConfig(enabled: false),
        debugIsRelease: true,
        allowInRelease: true,
      );
      expect(inspector.isActive, isFalse);
    });

    test('debug and profile builds are active by default', () {
      expect(NetInspector(debugIsRelease: false).isActive, isTrue);
      expect(NetInspector().isActive, isTrue);
    });

    test('allowInRelease defaults to false', () {
      expect(NetInspector().allowInRelease, isFalse);
    });
  });
}
