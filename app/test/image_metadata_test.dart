import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/image_metadata.dart';

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);

List<int> _jpegSegment(int marker, List<int> payload) =>
    [0xFF, marker, (payload.length + 2) >> 8, (payload.length + 2) & 0xFF, ...payload];

List<int> _pngChunk(String type, List<int> data) {
  final length = data.length;
  return [
    (length >> 24) & 0xFF,
    (length >> 16) & 0xFF,
    (length >> 8) & 0xFF,
    length & 0xFF,
    ...type.codeUnits,
    ...data,
    0,
    0,
    0,
    0,
  ];
}

void main() {
  test('JPEG APP1/EXIF and comments are stripped while image data stays', () {
    final jpeg = _bytes([
      0xFF,
      0xD8,
      ..._jpegSegment(0xE1, 'Exif\u0000\u0000GPS secret'.codeUnits),
      ..._jpegSegment(0xE0, 'JFIF'.codeUnits),
      ..._jpegSegment(0xFE, 'device name'.codeUnits),
      ..._jpegSegment(0xDA, [0x01, 0x02]),
      0x11,
      0x22,
      0xFF,
      0xD9,
    ]);
    final stripped = stripImageMetadata(jpeg);
    expect(String.fromCharCodes(stripped), isNot(contains('GPS')));
    expect(String.fromCharCodes(stripped), isNot(contains('device')));
    expect(String.fromCharCodes(stripped), contains('JFIF'));
    expect(stripped.sublist(0, 2), [0xFF, 0xD8]);
    expect(stripped, contains(0x11));
  });

  test('JPEG requires EOI and drops trailing and between-scan metadata', () {
    final jpeg = _bytes([
      0xFF, 0xD8,
      ..._jpegSegment(0xDA, [1]),
      0x11,
      0xFF, 0xD9,
      ..._jpegSegment(0xFE, 'GPS after eoi'.codeUnits),
    ]);
    final stripped = stripImageMetadata(jpeg);
    expect(String.fromCharCodes(stripped), isNot(contains('GPS')));
    expect(stripped.sublist(stripped.length - 2), [0xFF, 0xD9]);

    final progressive = _bytes([
      0xFF, 0xD8,
      ..._jpegSegment(0xDA, [1]),
      0x11,
      ..._jpegSegment(0xE1, 'Exif\u0000\u0000GPS between scans'.codeUnits),
      ..._jpegSegment(0xDA, [2]),
      0x22,
      0xFF, 0xD9,
    ]);
    final cleaned = stripImageMetadata(progressive);
    expect(String.fromCharCodes(cleaned), isNot(contains('GPS')));
    expect(cleaned.sublist(cleaned.length - 2), [0xFF, 0xD9]);
    expect(String.fromCharCodes(cleaned).contains('\u00DA'), isTrue);

    final truncated = _bytes([
      0xFF, 0xD8,
      ..._jpegSegment(0xDA, [1]),
      0x11,
    ]);
    expect(() => stripImageMetadata(truncated), throwsA(isA<ImageSanitizeException>()));
  });

  test('PNG text and eXIf chunks are stripped, IDAT stays', () {
    final png = _bytes([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      ..._pngChunk('IHDR', List.filled(13, 1)),
      ..._pngChunk('tEXt', 'GPS secret'.codeUnits),
      ..._pngChunk('eXIf', 'GPS'.codeUnits),
      ..._pngChunk('IDAT', [9, 8, 7]),
      ..._pngChunk('IEND', []),
    ]);
    final stripped = stripImageMetadata(png);
    expect(String.fromCharCodes(stripped), isNot(contains('GPS')));
    expect(String.fromCharCodes(stripped), contains('IDAT'));
    expect(stripped, contains(9));
  });

  test('WebP EXIF chunks are stripped and the RIFF size is updated', () {
    final webp = _bytes([
      ...'RIFF'.codeUnits,
      0,
      0,
      0,
      0,
      ...'WEBP'.codeUnits,
      ...'VP8 '.codeUnits,
      3,
      0,
      0,
      0,
      1,
      2,
      3,
      0,
      ...'EXIF'.codeUnits,
      3,
      0,
      0,
      0,
      ...'GPS'.codeUnits,
      0,
    ]);
    final stripped = stripImageMetadata(webp);
    expect(String.fromCharCodes(stripped), isNot(contains('GPS')));
    expect(String.fromCharCodes(stripped), contains('VP8 '));
    final riffSize = stripped[4] | (stripped[5] << 8) | (stripped[6] << 16) | (stripped[7] << 24);
    expect(riffSize, stripped.length - 8);
  });

  test('unknown or malformed bytes are rejected fail-closed', () {
    final data = _bytes([1, 2, 3, 4]);
    expect(() => stripImageMetadata(data), throwsA(isA<ImageSanitizeException>()));
    final malformedJpeg = _bytes([0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x10, 1, 2]);
    expect(() => stripImageMetadata(malformedJpeg), throwsA(isA<ImageSanitizeException>()));
  });

  test('JPEG keeps orientation without other EXIF, and preserves ICC/Adobe', () {
    final exif = <int>[
      0x45, 0x78, 0x69, 0x66, 0, 0,
      0x49, 0x49, 0x2A, 0, 8, 0, 0, 0,
      1, 0,
      0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0,
      0, 0, 0, 0,
    ];
    final jpeg = _bytes([
      0xFF, 0xD8,
      ..._jpegSegment(0xE1, 'Exif\u0000\u0000GPS secret'.codeUnits),
      ..._jpegSegment(0xE1, exif),
      ..._jpegSegment(0xE2, 'ICC_PROFILE'.codeUnits),
      ..._jpegSegment(0xEE, 'Adobe'.codeUnits),
      ..._jpegSegment(0xDA, [1]),
      0x11,
      0xFF, 0xD9,
    ]);
    final stripped = stripImageMetadata(jpeg);
    final text = String.fromCharCodes(stripped);
    expect(text, isNot(contains('GPS')));
    expect(text, contains('ICC_PROFILE'));
    expect(text, contains('Adobe'));
    var orientation = false;
    for (var i = 0; i + 12 <= stripped.length; i++) {
      if (stripped[i] == 0x01 && stripped[i + 1] == 0x12 && stripped[i + 8] == 0 && stripped[i + 9] == 6) {
        orientation = true;
        break;
      }
    }
    expect(orientation, isTrue);
  });

  test('WebP clears EXIF/XMP flag bits in VP8X and PNG drops trailing data', () {
    final webp = _bytes([
      ...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits,
      ...'VP8X'.codeUnits, 10, 0, 0, 0, 0x2C, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      ...'EXIF'.codeUnits, 1, 0, 0, 0, 0x47, 0,
      ...'XMP '.codeUnits, 1, 0, 0, 0, 0x58, 0,
    ]);
    final strippedWebp = stripImageMetadata(webp);
    expect(strippedWebp[20], 0x20);
    expect(String.fromCharCodes(strippedWebp), isNot(contains('EXIF')));

    final png = _bytes([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      ..._pngChunk('IHDR', List.filled(13, 1)),
      ..._pngChunk('tEXt', 'GPS secret'.codeUnits),
      ..._pngChunk('IEND', []),
      ...'GPS'.codeUnits,
    ]);
    final strippedPng = stripImageMetadata(png);
    expect(String.fromCharCodes(strippedPng), isNot(contains('GPS')));
  });
}
