import 'dart:io';

/// CLI verifier (`dart run net_inspector:verify [dir] [--allow <file>]...`).
///
/// Scans files under `lib/` (or `dir`) for `package:net_inspector` imports or
/// exports and exits non-zero if found, preventing dev-only dependencies from
/// leaking into release.
///
/// `--allow <file>` (repeatable) skips one file: for apps with flavors, whose
/// single dev-tools file under `lib/` is imported only by the development and
/// staging entry points. It can't tell whether production reaches that file.
void main(List<String> args) {
  var targetPath = 'lib';
  final allowed = <String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--allow') {
      if (i + 1 >= args.length) {
        stderr.writeln(
          '--allow needs a file path, e.g. --allow lib/dev_tools/http_inspector.dart',
        );
        exit(64);
      }
      allowed.add(_normalized(args[++i]));
    } else if (arg.startsWith('--allow=')) {
      allowed.add(_normalized(arg.substring('--allow='.length)));
    } else {
      targetPath = arg;
    }
  }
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

  final skipped = <String>[];
  for (final entity in targetDir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      if (allowed.contains(_normalized(entity.path))) {
        skipped.add(entity.path);
        continue;
      }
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
      'dev entrypoints outside lib/ (e.g. dev/main_dev.dart).\n'
      'Apps with flavors: keep one dev-tools file under lib/ and pass it with '
      '--allow <file>.\n',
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
  for (final path in skipped) {
    stdout.writeln('   allowed (not checked): $path');
  }
  exit(0);
}

String _normalized(String path) => File(path).absolute.uri.normalizePath().path;
