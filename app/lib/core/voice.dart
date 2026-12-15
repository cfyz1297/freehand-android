import 'package:flutter/services.dart';

/// Android TextToSpeech and SpeechRecognizer bridges; silently unavailable on builds without them.
class Voice {
  Voice._();
  static const _channel = MethodChannel('io.github.cfyz1297.freehand/voice');
  static const _speech = MethodChannel('io.github.cfyz1297.freehand/speech');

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

  /// One utterance from the system recognizer; null when unavailable, denied or unrecognized.
  static Future<String?> listen() async {
    try {
      final text = await _speech.invokeMethod<String>('listen');
      return text == null || text.trim().isEmpty ? null : text.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
