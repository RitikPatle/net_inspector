import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  group('BodyCodec', () {
    test('decodes JSON body and formats json', () {
      final jsonStr = '{"name":"net_inspector","version":1}';
      final bytes = utf8.encode(jsonStr);

      final decoded = BodyCodec.decode(
        rawBytes: bytes,
        maxBodyBytes: 1024,
        headers: {'content-type': 'application/json'},
      );

      expect(decoded.type, BodyType.json);
      expect(decoded.isJson, isTrue);
      expect(decoded.isText, isTrue);
      expect(decoded.text, jsonStr);
      expect(decoded.isTruncated, isFalse);
      expect(decoded.formattedJson, contains('\n  "name": "net_inspector"'));
    });

    test('decompresses gzip content', () {
      final text = 'Hello gzip world!';
      final gzipped = gzip.encode(utf8.encode(text));

      final decoded = BodyCodec.decode(
        rawBytes: gzipped,
        maxBodyBytes: 1024,
        headers: {'content-encoding': 'gzip'},
      );

      expect(decoded.isGzipped, isTrue);
      expect(decoded.text, text);
    });

    test('truncates when exceeding maxBodyBytes', () {
      final longText = 'A' * 200;
      final bytes = utf8.encode(longText);

      final decoded = BodyCodec.decode(rawBytes: bytes, maxBodyBytes: 50);

      expect(decoded.isTruncated, isTrue);
      expect(decoded.bytes.length, 50);
      expect(decoded.rawLength, 200);
    });

    test('detects image body type', () {
      final decoded = BodyCodec.decode(
        rawBytes: [0x89, 0x50, 0x4e, 0x47],
        maxBodyBytes: 1024,
        headers: {'content-type': 'image/png'},
      );

      expect(decoded.type, BodyType.image);
    });

    test('detects binary content when bytes contain control characters', () {
      final decoded = BodyCodec.decode(
        rawBytes: [0x00, 0x01, 0x02, 0x03],
        maxBodyBytes: 1024,
      );

      expect(decoded.type, BodyType.binary);
    });
  });
}
