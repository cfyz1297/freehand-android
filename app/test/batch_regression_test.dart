import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chat batch actions stay wired', () {
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    final composer = File('lib/ui/chat/composer.dart').readAsStringSync();
    final controller = File('lib/state/chat_controller.dart').readAsStringSync();
    expect(chat, contains('onRegenerate'));
    expect(chat, contains('_sendQueuedNow'));
    expect(chat, contains('_editLast'));
    expect(composer, contains("'interrupt'"));
    expect(composer, contains('CallbackShortcuts'));
    expect(controller, contains("mode == 'interrupt'"));
    expect(controller, contains('editLast'));
  });

  test('settings search, feel and voice are wired', () {
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    expect(settings, contains('SettingsSearchScreen'));
    expect(settings, contains('setHaptics'));
    expect(settings, contains('setSounds'));
    expect(chat, contains('Voice.speak'));
    expect(File('lib/core/voice.dart').existsSync(), isTrue);
  });

  test('all features hub and chat scale are reachable', () {
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    expect(settings, contains('AllFeaturesScreen'));
    expect(settings, contains('chatScale'));
    expect(File('lib/ui/settings/all_features_screen.dart').existsSync(), isTrue);
  });
}
