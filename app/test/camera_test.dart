import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/camera.dart';
import 'package:image_picker/image_picker.dart';

Uint8List _jpeg() => Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDA, 0x00, 0x02, 0x11, 0xFF, 0xD9]);

void main() {
  test('capturePhoto strips EXIF from camera bytes', () async {
    final payload = 'Exif\u0000\u0000GPS secret'.codeUnits;
    final jpeg = <int>[
      0xFF,
      0xD8,
      0xFF,
      0xE1,
      ((payload.length + 2) >> 8) & 0xFF,
      (payload.length + 2) & 0xFF,
      ...payload,
      0xFF,
      0xDA,
      0x00,
      0x02,
      0x11,
      0xFF,
      0xD9,
    ];
    final captured = await capturePhoto(
      capture: () async => XFile.fromData(Uint8List.fromList(jpeg), path: 'camera.jpg'),
    );
    expect(captured, isNotNull);
    expect(String.fromCharCodes(captured!.bytes), isNot(contains('GPS')));
  });

  test('capturePhoto returns a sanitized camera file', () async {
    final captured = await capturePhoto(
      capture: () async => XFile.fromData(_jpeg(), path: '../../evil shot.JPG'),
    );
    expect(captured, isNotNull);
    expect(captured!.name, 'evil_shot.JPG');
    expect(captured.bytes.sublist(0, 2), [0xFF, 0xD8]);
  });

  test('capturePhoto returns null on cancel or empty data', () async {
    expect(await capturePhoto(capture: () async => null), isNull);
    expect(
      await capturePhoto(capture: () async => XFile.fromData(Uint8List(0), name: 'empty.jpg')),
      isNull,
    );
  });

  test('lost camera data is recovered through the same safe path', () async {
    final recovered = await recoverLostCameraImages(
      recover: () async => LostDataResponse(
        file: XFile.fromData(_jpeg(), path: '../shot.jpg'),
        type: RetrieveType.image,
      ),
    );
    expect(recovered.single.name, 'shot.jpg');
    expect(recovered.single.bytes.sublist(0, 2), [0xFF, 0xD8]);
  });

  test('recoverLostCameraImages returns empty when there is nothing to recover', () async {
    expect(await recoverLostCameraImages(recover: () async => LostDataResponse.empty()), isEmpty);
  });
}
