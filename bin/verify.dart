import 'dart:io';

/// CLI verifier (`dart run net_inspector:verify`).
///
/// Scans files under `lib/` for `package:net_inspector` imports or exports
/// and exits non-zero if found, preventing dev-only dependencies from leaking into release.
void main(List<String> args) {
  final targetPath = args.isNotEmpty ? args.first : 'lib';
  final targetDir = Directory(targetPath);

  if (!targetDir.existsSync()) {
    stdout.writeln('Directory not found: ${targetDir.path}');
    exit(0);
  }

  final violations = <String>[];
  // A quoted `package:net_inspector/...` URI. This matches plain and
  // conditional imports/exports (including `if (...)` continuation lines)
  // and `part` directives, but not packages whose name merely starts with
  // `net_inspector` (such as `net_inspector_example`).
  final packageUri = RegExp(r'''['"]package:net_inspector/''');

  for (final entity in targetDir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      final lines = entity.readAsLinesSync();
      var inBlockComment = false;
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (inBlockComment) {
          if (line.contains('*/')) inBlockComment = false;
          continue;
        }
        if (line.startsWith('/*')) {
          inBlockComment = !line.contains('*/');
          continue;
        }
        if (line.startsWith('//')) continue;
        if (packageUri.hasMatch(line)) {
          violations.add('${entity.path}:${i + 1}: $line');
        }
      }
    }
  }

  if (violations.isNotEmpty) {
    stderr.writeln(
      '❌ RELEASE SAFETY VIOLATION: package:net_inspector imported or exported under lib/',
    );
    stderr.writeln(
      'net_inspector is a dev dependency and must only be imported from '
      'dev entrypoints outside lib/ (e.g. dev/main_dev.dart).\n',
    );
    stderr.writeln('Found ${violations.length} illegal import/export line(s):');
    for (final v in violations) {
      stderr.writeln('  - $v');
    }
    exit(1);
  }

  stdout.writeln(
    '✅ net_inspector release check passed: 0 imports/exports under ${targetDir.path}',
  );
  exit(0);
}
