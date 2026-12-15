import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'image_metadata.dart';

class CapturedImage {
  const CapturedImage({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

typedef CameraCapture = Future<XFile?> Function();
typedef LostCameraRecovery = Future<LostDataResponse> Function();

String _safeName(String raw, DateTime now) {
  final base = raw.replaceAll('\\', '/').split('/').last.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
  final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'camera_${now.millisecondsSinceEpoch}.jpg';
  return cleaned.length > 120 ? cleaned.substring(cleaned.length - 120) : cleaned;
}

Future<CapturedImage?> capturePhoto({CameraCapture? capture}) async {
  final usingDefault = capture == null;
  final pick = capture ??
      () => ImagePicker().pickImage(
            source: ImageSource.camera,
            maxWidth: 2048,
            maxHeight: 2048,
            imageQuality: 90,
          );
  final file = await pick();
  if (file == null) return null;
  try {
    final raw = await file.readAsBytes();
    if (raw.isEmpty) return null;
    final bytes = stripImageMetadata(raw);
    return CapturedImage(name: _safeName(file.name, DateTime.now()), bytes: bytes);
  } finally {
    if (usingDefault) {
      // image_picker leaves camera shots in the app cache; the bytes are in memory now.
      try {
        await File(file.path).delete();
      } catch (_) {}
    }
  }
}

Future<List<CapturedImage>> recoverLostCameraImages({LostCameraRecovery? recover}) async {
  final usingDefault = recover == null;
  final response = await (recover ?? () => ImagePicker().retrieveLostData())();
  if (response.isEmpty) return const [];
  if (response.exception != null) throw response.exception!;
  final files = <XFile>[
    if (response.files != null && response.files!.isNotEmpty) ...response.files!,
    if (response.files == null || response.files!.isEmpty) if (response.file != null) response.file!,
  ];
  final now = DateTime.now();
  final result = <CapturedImage>[];
  for (final file in files) {
    try {
      final raw = await file.readAsBytes();
      if (raw.isEmpty) continue;
      final bytes = stripImageMetadata(raw);
      result.add(CapturedImage(name: _safeName(file.name, now), bytes: bytes));
    } finally {
      if (usingDefault) {
        try {
          await File(file.path).delete();
        } catch (_) {}
      }
    }
  }
  return result;
}
