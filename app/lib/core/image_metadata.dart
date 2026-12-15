import 'dart:typed_data';

class ImageSanitizeException implements Exception {
  const ImageSanitizeException();

  @override
  String toString() => 'Only JPEG, PNG and WebP images can be attached safely';
}

/// Removes common EXIF/XMP/text metadata from JPEG, PNG and WebP before upload.
/// Throws [ImageSanitizeException] for unsupported or malformed image data.
Uint8List stripImageMetadata(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    final result = _stripJpeg(bytes);
    if (result == null) throw const ImageSanitizeException();
    return result;
  }
  if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
    final result = _stripPng(bytes);
    if (result == null) throw const ImageSanitizeException();
    return result;
  }
  if (bytes.length >= 12 && _ascii(bytes, 0, 4) == 'RIFF' && _ascii(bytes, 8, 12) == 'WEBP') {
    final result = _stripWebp(bytes);
    if (result == null) throw const ImageSanitizeException();
    return result;
  }
  throw const ImageSanitizeException();
}

String _ascii(Uint8List bytes, int start, int end) => String.fromCharCodes(bytes.sublist(start, end));

int _u32be(Uint8List bytes, int at) =>
    (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3];

Uint8List? _stripJpeg(Uint8List bytes) {
  final out = BytesBuilder(copy: false)..add([0xFF, 0xD8]);
  var i = 2;
  var seenSos = false;
  var seenEoi = false;
  while (i < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final markerStart = i;
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) return null;
    final marker = bytes[i++];
    if (marker == 0xD9) {
      out.add(bytes.sublist(markerStart, i));
      seenEoi = true;
      break;
    }
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      out.add([0xFF, marker]);
      continue;
    }
    if (i + 2 > bytes.length) return null;
    final length = (bytes[i] << 8) | bytes[i + 1];
    if (length < 2 || i + length > bytes.length) return null;
    final end = i + length;
    final payloadStart = i + 2;
    final drop = marker == 0xFE || marker == 0xE1 || marker == 0xED;
    if (!drop) out.add(bytes.sublist(markerStart, end));
    if (marker == 0xE1) {
      final orientation = _exifOrientation(bytes, payloadStart, end);
      if (orientation != null && orientation != 1) out.add(_orientationApp1(orientation));
    }
    i = end;
    if (marker == 0xDA) {
      seenSos = true;
      final scanStart = i;
      while (i < bytes.length) {
        if (bytes[i] != 0xFF) {
          i++;
          continue;
        }
        final ffStart = i;
        var j = i + 1;
        while (j < bytes.length && bytes[j] == 0xFF) {
          j++;
        }
        if (j >= bytes.length) return null;
        final next = bytes[j];
        if (next == 0x00 || (next >= 0xD0 && next <= 0xD7)) {
          i = j + 1;
          continue;
        }
        i = ffStart;
        break;
      }
      out.add(bytes.sublist(scanStart, i));
    }
  }
  if (!seenSos || !seenEoi) return null;
  return out.takeBytes();
}

Uint8List? _stripPng(Uint8List bytes) {
  final out = BytesBuilder(copy: false)..add(bytes.sublist(0, 8));
  var i = 8;
  while (i + 12 <= bytes.length) {
    final length = _u32be(bytes, i);
    if (length < 0 || i + 12 + length > bytes.length) return null;
    final type = _ascii(bytes, i + 4, i + 8);
    final end = i + 12 + length;
    final drop = const {'eXIf', 'tEXt', 'iTXt', 'zTXt', 'tIME'}.contains(type);
    if (!drop) out.add(bytes.sublist(i, end));
    i = end;
    if (type == 'IEND') break;
  }
  return out.takeBytes();
}

int? _exifOrientation(Uint8List bytes, int start, int end) {
  if (end - start < 14) return null;
  if (String.fromCharCodes(bytes.sublist(start, start + 6)) != 'Exif\u0000\u0000') return null;
  final tiff = start + 6;
  final little = bytes[tiff] == 0x49 && bytes[tiff + 1] == 0x49;
  final big = bytes[tiff] == 0x4D && bytes[tiff + 1] == 0x4D;
  if (!little && !big) return null;
  int u16(int at) => little ? bytes[at] | (bytes[at + 1] << 8) : (bytes[at] << 8) | bytes[at + 1];
  int u32(int at) =>
      little ? bytes[at] | (bytes[at + 1] << 8) | (bytes[at + 2] << 16) | (bytes[at + 3] << 24)
          : (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3];
  if (u16(tiff + 2) != 42) return null;
  final ifd = tiff + u32(tiff + 4);
  if (ifd < tiff || ifd + 2 > end) return null;
  final count = u16(ifd);
  for (var i = 0; i < count; i++) {
    final entry = ifd + 2 + i * 12;
    if (entry + 12 > end) return null;
    if (u16(entry) == 0x0112 && u16(entry + 2) == 3 && u32(entry + 4) >= 1) {
      final value = u16(entry + 8);
      return value >= 1 && value <= 8 ? value : null;
    }
  }
  return null;
}

List<int> _orientationApp1(int orientation) {
  final payload = <int>[
    0x45, 0x78, 0x69, 0x66, 0, 0, // Exif\0\0
    0x4D, 0x4D, 0, 42, 0, 0, 0, 8, // big-endian TIFF header, IFD0 at 8
    0, 1, // one entry
    0x01, 0x12, 0, 3, 0, 0, 0, 1, // Orientation, SHORT, count 1
    0, orientation, 0, 0,
    0, 0, 0, 0, // no next IFD
  ];
  final length = payload.length + 2;
  return [0xFF, 0xE1, (length >> 8) & 0xFF, length & 0xFF, ...payload];
}

Uint8List? _stripWebp(Uint8List bytes) {
  final out = BytesBuilder(copy: false)..add(bytes.sublist(0, 12));
  var i = 12;
  while (i + 8 <= bytes.length) {
    final type = _ascii(bytes, i, i + 4);
    final length = bytes[i + 4] | (bytes[i + 5] << 8) | (bytes[i + 6] << 16) | (bytes[i + 7] << 24);
    if (length < 0) return null;
    final end = i + 8 + length;
    final paddedEnd = end + (length.isOdd ? 1 : 0);
    if (paddedEnd > bytes.length) return null;
    if (type != 'EXIF' && type != 'XMP ') {
      if (type == 'VP8X') {
        final chunk = Uint8List.fromList(bytes.sublist(i, paddedEnd));
        if (length >= 1) chunk[8] &= ~(0x08 | 0x04);
        out.add(chunk);
      } else {
        out.add(bytes.sublist(i, paddedEnd));
      }
    }
    i = paddedEnd;
  }
  if (i != bytes.length) return null;
  final result = out.takeBytes();
  final size = result.length - 8;
  result[4] = size & 0xFF;
  result[5] = (size >> 8) & 0xFF;
  result[6] = (size >> 16) & 0xFF;
  result[7] = (size >> 24) & 0xFF;
  return result;
}
