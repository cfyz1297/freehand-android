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
    expect(File('lib/core/camera.dart').existsSync(), isTrue);
    expect(chat, contains('_openAttachmentMenu'));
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

  test('runtime reset keeps user data unless deletion is explicitly confirmed', () {
    final installer = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeInstaller.kt').readAsStringSync();
    final controller = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeController.kt').readAsStringSync();
    final activity = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt').readAsStringSync();
    final bridge = File('lib/data/runtime.dart').readAsStringSync();
    final state = File('lib/state/app_state.dart').readAsStringSync();
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    expect(installer, contains('fun deleteRuntime(deleteData: Boolean)'));
    expect(installer, contains('if (deleteData && existsNoFollow(home) && !deleteTree(home))'));
    expect(installer, isNot(contains('.deleteRecursively()')));
    expect(installer, isNot(contains('.copyRecursively(')));
    expect(installer, contains('private fun deleteTree(file: File): Boolean'));
    expect(installer, contains('LinkOption.NOFOLLOW_LINKS'));
    expect(installer, contains('StandardOpenOption.CREATE_NEW'));
    expect(installer, contains('Files.isSymbolicLink(entry)'));
    expect(controller, contains('fun resetAsync(deleteData: Boolean'));
    expect(controller, contains('installer.deleteRuntime(deleteData)'));
    expect(activity, contains('"reset" -> controller.resetAsync'));
    expect(bridge, contains("invokeMethod('reset'"));
    expect(state, contains('Future<void> resetRuntime'));
    expect(settings, contains("'Reset Linux runtime'"));
    expect(settings, contains("'Delete local data'"));
  });

  test('voice partials, cancellation and read-aloud filtering are wired', () {
    final speech = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/SpeechBridge.kt').readAsStringSync();
    final activity = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/MainActivity.kt').readAsStringSync();
    final voice = File('lib/core/voice.dart').readAsStringSync();
    final chat = File('lib/ui/chat/chat_screen.dart').readAsStringSync();
    expect(speech, contains('EXTRA_PARTIAL_RESULTS, true'));
    expect(speech, contains('emit("partial"'));
    expect(speech, contains('"cancelled"'));
    expect(activity, contains('SPEECH_EVENTS'));
    expect(activity, contains('speech.setSink'));
    expect(voice, contains('speechText'));
    expect(voice, contains("EventChannel('io.github.cfyz1297.freehand/speech/events')"));
    expect(voice, contains('static Future<void> cancel()'));
    expect(chat, contains('Voice.partials'));
    expect(chat, contains('_applyDictation'));
    expect(chat, contains('Voice.cancel'));
    expect(chat, contains('voiceLocale'));
    final voiceBridge = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/VoiceBridge.kt').readAsStringSync();
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    expect(voiceBridge, contains('Locale.forLanguageTag(languageTag)'));
    expect(voiceBridge, contains('fun voices('));
    expect(voiceBridge, contains('voiceName'));
    expect(activity, contains('call.argument<String>("locale")'));
    expect(activity, contains('"voices"'));
    expect(settings, contains("'Read aloud language'"));
    expect(settings, contains("'Reading voice'"));
    expect(File('lib/state/app_state.dart').readAsStringSync(), contains('setVoiceLocale'));
    expect(File('lib/state/app_state.dart').readAsStringSync(), contains('setVoiceName'));
    expect(chat, contains('voiceName'));
    expect(chat, contains('preferOffline'));
    expect(speech, contains('EXTRA_PREFER_OFFLINE'));
    expect(speech, contains('EXTRA_LANGUAGE_PREFERENCE'));
    expect(speech, contains('queryIntentServices'));
    expect(speech, contains('createSpeechRecognizer(activity, it)'));
    expect(settings, contains("'Prefer on-device recognition'"));
    expect(settings, contains("'Recognition service'"));
    expect(File('lib/state/app_state.dart').readAsStringSync(), contains('setVoiceOffline'));
    expect(File('lib/state/app_state.dart').readAsStringSync(), contains('setSpeechService'));
    expect(chat, contains('speechService'));
  });

  test('batch chat actions are wired through AppState', () {
    final state = File('lib/state/app_state.dart').readAsStringSync();
    final drawer = File('lib/ui/sessions/session_drawer.dart').readAsStringSync();
    expect(state, contains('Future<void> archiveSessions'));
    expect(state, contains('Future<void> deleteSessions'));
    expect(drawer, contains("'Select'"));
    expect(drawer, contains('_archiveSelected'));
    expect(drawer, contains('_deleteSelected'));
  });

  test('update checker is reachable from settings and stays fail-closed', () {
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    final checker = File('lib/core/update_checker.dart').readAsStringSync();
    expect(settings, contains("'Check for updates'"));
    expect(settings, contains('_checkUpdates'));
    expect(checker, contains('api.github.com/repos/'));
    expect(checker, contains("uri.host != 'github.com'"));
    expect(checker, contains('isNewerVersion'));
  });

  test('diagnostics can ask the active model and HomeShell adopts the new chat', () {
    final diagnostics = File('lib/core/diagnostics.dart').readAsStringSync();
    final state = File('lib/state/app_state.dart').readAsStringSync();
    final settings = File('lib/ui/settings/settings_screen.dart').readAsStringSync();
    final shell = File('lib/ui/shell/home_shell.dart').readAsStringSync();
    expect(diagnostics, contains('String diagnosticsPrompt('));
    expect(state, contains('Future<ChatController> startDiagnosticsChat'));
    expect(settings, contains("'Ask AI'"));
    expect(settings, contains('startDiagnosticsChat'));
    expect(shell, contains('app.activeChat'));
  });

  test('engine logs redact tokens at the native source and manual URLs are validated', () {
    final controller = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeController.kt').readAsStringSync();
    final state = File('lib/state/app_state.dart').readAsStringSync();
    final sheet = File('lib/ui/common/connect_server_sheet.dart').readAsStringSync();
    expect(controller, contains('token=)[^&'));
    expect(controller, contains('Bearer'));
    expect(controller, contains('x-api-key'));
    expect(controller, contains('authorization|credential'));
    expect(controller, contains('AIza'));
    expect(controller, contains('Cookie'));
    expect(controller, contains('Authorization'));
    final installer = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeInstaller.kt').readAsStringSync();
    expect(installer, contains('verifyRootfsAsset'));
    expect(installer, contains('safeParent'));
    expect(installer, contains('Create symlinks only after regular files'));
    expect(installer, contains('Files.isSymbolicLink(ancestor.toPath())'));
    expect(installer, contains('resolv.delete()'));
    expect(state, contains('parseServerUrl'));
    expect(state, contains('migrationFailed'));
    expect(state, contains('manual_token'));
    expect(sheet, contains('parseServerUrl'));
  });

  test('Android permits cleartext only for the loopback server', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final network = File('android/app/src/main/res/xml/network_security_config.xml').readAsStringSync();
    expect(manifest, contains('android:networkSecurityConfig="@xml/network_security_config"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(network, contains('<base-config cleartextTrafficPermitted="false"/>'));
    expect(network, contains('127.0.0.1'));
    expect(network, contains('localhost'));
  });

  test('the persistent runtime notification can stop the engine', () {
    final service = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/RuntimeService.kt').readAsStringSync();
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(service, contains('const val ACTION_STOP'));
    expect(service, contains('addAction(stopAction)'));
    expect(service, contains('RuntimeStopReceiver'));
    expect(service, contains('stopAsync'));
    expect(manifest, contains('android:name=".RuntimeStopReceiver"'));
    expect(File('android/app/src/main/res/drawable/ic_stop.xml').existsSync(), isTrue);
  });

  test('external links are restricted to https or local preview and sign-in is guarded', () {
    final utils = File('lib/core/url_utils.dart').readAsStringSync();
    final provider = File('lib/ui/chat/provider_sheet.dart').readAsStringSync();
    final connections = File('lib/ui/settings/connections_screen.dart').readAsStringSync();
    final limits = File('lib/ui/settings/limits_screen.dart').readAsStringSync();
    final workbench = File('lib/ui/workbench/workbench_sheet.dart').readAsStringSync();
    expect(utils, contains('externalHttpUri'));
    expect(provider, contains('openExternalUrl(url)'));
    expect(provider, contains('safeHttpBase'));
    expect(connections, contains('safeHttpBase'));
    expect(limits, contains('openExternalUrl'));
    expect(workbench, contains('externalHttpUri(previewUrl)'));
  });

  test('native speech/voice lifecycle and release signing have fail-closed guards', () {
    final voice = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/VoiceBridge.kt').readAsStringSync();
    final speech = File('android/app/src/main/kotlin/io/github/cfyz1297/freehand/SpeechBridge.kt').readAsStringSync();
    final release = File('../.github/workflows/release.yml').readAsStringSync();
    final ci = File('../.github/workflows/ci.yml').readAsStringSync();
    final update = File('lib/core/update_checker.dart').readAsStringSync();
    expect(voice, contains('initFinished'));
    expect(speech, contains('generation'));
    expect(speech, contains('pendingPermissionCode'));
    expect(release, contains('Require release signing secrets'));
    expect(release, contains('Verify APK signature'));
    expect(release, contains('CN=Android Debug'));
    expect(release, contains(r'[ -z "$FREEHAND_CERT_SHA256" ]'));
    expect(release, contains(r'ACTUAL" != "$EXPECTED"'));
    expect(ci, isNot(contains('FREEHAND_KEYSTORE_BASE64')));
    expect(ci, contains("'pytest==9.2.0'"));
    expect(ci, contains("'anthropic==1.17.0'"));
    expect(update, contains('hasMatch(version)'));
  });
}
