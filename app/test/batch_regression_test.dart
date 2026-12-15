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

  test('model picking uses the requested connection and persists it', () {
    final catalog = File('lib/ui/chat/model_catalog.dart').readAsStringSync();
    final home = File('lib/ui/shell/home_shell.dart').readAsStringSync();
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    expect(catalog, contains('requested?.id'));
    expect(home, contains("'model': model"));
    expect(chat, contains("'model': choice.model"));
    expect(File('lib/ui/settings/advanced_screen.dart').existsSync(), isFalse);
  });

  test('model picking uses the requested connection and persists it', () {
    final catalog = File('lib/ui/chat/model_catalog.dart').readAsStringSync();
    final home = File('lib/ui/shell/home_shell.dart').readAsStringSync();
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    final provider = File('lib/ui/chat/provider_sheet.dart').readAsStringSync();
    expect(catalog, contains('requested?.id'));
    expect(home, contains("'model': model"));
    expect(chat, contains("'model': choice.model"));
    expect(provider, contains('/inference/go/openai/v1/models'));
    expect(File('lib/data/opencode_models.dart').readAsStringSync(), contains('deepseek-v4.1-flash'));
    expect(catalog, contains('openCodeGoModels'));
    expect(File('lib/ui/settings/advanced_screen.dart').existsSync(), isFalse);
  });

  test('all features hub and chat scale are reachable', () {
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    expect(settings, contains('AllFeaturesScreen'));
    expect(settings, contains('chatScale'));
    expect(File('lib/ui/settings/all_features_screen.dart').existsSync(), isTrue);
  });

  test('input, voice and notification settings are wired', () {
    final app = File('lib/state/app_state.dart').readAsStringSync();
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    final composer = File('lib/ui/chat/composer.dart').readAsStringSync();
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    expect(settings, contains('setEnterSends'));
    expect(settings, contains('setNotifyFinished'));
    expect(settings, contains('setNotifyFailed'));
    expect(composer, contains('widget.enterSends'));
    expect(composer, contains('onVoice'));
    expect(chat, contains('Voice.listen'));
    expect(app, contains('notifyFinished'));
    expect(app, contains('notifyFailed'));
    expect(File('lib/core/voice.dart').readAsStringSync(), contains('/speech'));
  });

  test('active chat workbench is reachable from all features', () {
    final all = File('lib/ui/settings/all_features_screen.dart').readAsStringSync();
    expect(all, contains('activeChat'));
    expect(all, contains('showWorkbenchSheet'));
  });

  test('manual server token uses the Android keystore vault', () {
    final app = File('lib/state/app_state.dart').readAsStringSync();
    final activity = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt').readAsStringSync();
    expect(app, contains('saveToken'));
    expect(app, contains('loadToken'));
    expect(app, contains('clearToken'));
    expect(activity, contains('saveToken'));
    expect(File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/TokenVault.kt').existsSync(), isTrue);
  });
}
