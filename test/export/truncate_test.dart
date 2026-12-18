import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/src/export/truncate.dart';

void main() {
  group('capExportText', () {
    test('leaves short text and null limit alone', () {
      expect(capExportText('hello', 10), 'hello');
      expect(capExportText('hello', 5), 'hello');
      expect(capExportText('hello', null), 'hello');
    });

    test('cuts long text and marks it', () {
      expect(
        capExportText('abcdefghij', 4),
        'abcd…[truncated by net_inspector]',
      );
    });

    test('does not split an emoji in half', () {
      // "a😀b": the emoji is two UTF-16 units at index 1 and 2.
      final out = capExportText('a😀b', 2);
      expect(out, 'a…[truncated by net_inspector]');
    });

    test('a zero limit gives only the marker', () {
      expect(capExportText('abc', 0), '…[truncated by net_inspector]');
    });
  });
}
