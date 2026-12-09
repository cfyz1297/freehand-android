import 'package:flutter/services.dart';

/// Android TextToSpeech bridge; silently unavailable on builds without it.
class Voice {
  Voice._();
  static const _channel = MethodChannel('io.github.cfyz1297.freehand/voice');

  static Future<void> speak(String text) async {
    try {
      await _channel.invokeMethod<void>('speak', {'text': text});
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
