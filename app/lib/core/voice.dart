import 'package:flutter/services.dart';

class VoiceInfo {
  const VoiceInfo({required this.name, required this.locale, required this.local});
  final String name;
  final String locale;
  final bool local;
}

class SpeechServiceInfo {
  const SpeechServiceInfo({required this.id, required this.label, required this.packageName});
  final String id;
  final String label;
  final String packageName;
}

/// Android TextToSpeech and SpeechRecognizer bridges; silently unavailable on builds without them.
class Voice {
  Voice._();
  static const _channel = MethodChannel('io.github.cfyz1297.freehand/voice');
  static const _speech = MethodChannel('io.github.cfyz1297.freehand/speech');
  static const _speechEvents = EventChannel('io.github.cfyz1297.freehand/speech/events');

  static Stream<String> get partials => _speechEvents
      .receiveBroadcastStream()
      .map((event) => event is Map && event['type'] == 'partial' ? '${event['text'] ?? ''}' : '')
      .where((text) => text.isNotEmpty);

  static Future<void> speak(String text, {String locale = 'system', String voice = ''}) async {
    final clean = speechText(text);
    if (clean.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('speak', {
        'text': clean,
        'locale': locale == 'system' ? '' : locale,
        'voice': voice,
      });
    } catch (_) {}
  }

  static Future<List<VoiceInfo>> voices() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('voices');
      return (raw ?? const [])
          .whereType<Map>()
          .map((item) => VoiceInfo(
                name: '${item['name'] ?? ''}',
                locale: '${item['locale'] ?? ''}',
                local: item['local'] == true,
              ))
          .where((voice) => voice.name.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  static Future<List<SpeechServiceInfo>> speechServices() async {
    try {
      final raw = await _speech.invokeMethod<List<dynamic>>('services');
      return (raw ?? const [])
          .whereType<Map>()
          .map((item) => SpeechServiceInfo(
                id: '${item['id'] ?? ''}',
                label: '${item['label'] ?? ''}',
                packageName: '${item['package'] ?? ''}',
              ))
          .where((service) => service.id.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// One utterance from the system recognizer; null when unavailable, denied or unrecognized.
  static Future<String?> listen({String locale = 'system', bool preferOffline = false, String service = ''}) async {
    try {
      final text = await _speech.invokeMethod<String>('listen', {
        'locale': locale == 'system' ? '' : locale,
        'preferOffline': preferOffline,
        'service': service,
      });
      return text == null || text.trim().isEmpty ? null : text.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> cancel() async {
    try {
      await _speech.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Not listening on this build.
    } on PlatformException {
      // Nothing left to cancel.
    }
  }
}

/// Read-aloud skips fenced code, inline code, tables and raw URLs; links keep their label.
String speechText(String markdown) {
  var text = markdown.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
  final kept = <String>[];
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (RegExp(r'^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$').hasMatch(trimmed)) continue;
    if ('|'.allMatches(trimmed).length >= 2) continue;
    kept.add(trimmed
        .replaceFirst(RegExp(r'^#{1,6}\s+'), '')
        .replaceFirst(RegExp(r'^[-*+]\s+'), '')
        .replaceFirst(RegExp(r'^\d+[.)]\s+'), ''));
  }
  text = kept.join(' ');
  text = text.replaceAllMapped(RegExp(r'!\[([^\]]*)\]\([^)]*\)'), (m) => m[1] ?? '');
  text = text.replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1] ?? '');
  text = text.replaceAll(RegExp(r'https?://\S+'), ' ');
  text = text.replaceAll(RegExp(r'`([^`]*)`'), ' ');
  text = text.replaceAll(RegExp(r'[*_~]+'), '');
  text = text.replaceAll(RegExp(r'<[^>]+>'), ' ');
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
