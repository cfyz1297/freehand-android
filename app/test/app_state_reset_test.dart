import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRuntime extends RuntimeBridge {
  bool? deletedData;
  int resets = 0;
  int saveCalls = 0;
  int clearCalls = 0;
  bool saveSucceeds = true;
  String? storedToken;

  @override
  Future<RuntimeStatus> status() async => RuntimeStatus.idle;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> saveToken(String token) async {
    saveCalls++;
    if (!saveSucceeds) return false;
    storedToken = token;
    return true;
  }

  @override
  Future<String?> loadToken() async => storedToken;

  @override
  Future<bool> clearToken() async {
    clearCalls++;
    storedToken = null;
    return true;
  }

  @override
  Future<RuntimeStatus> resetRuntime({bool deleteData = false}) async {
    deletedData = deleteData;
    resets++;
    return const RuntimeStatus(phase: 'notInstalled');
  }
}

void main() {
  test('resetRuntime keeps conversations by default and passes deleteData explicitly', () async {
    final runtime = _FakeRuntime();
    final app = AppState(runtime: runtime);
    await app.resetRuntime();
    expect(runtime.resets, 1);
    expect(runtime.deletedData, isFalse);
    expect(app.runtime.phase, 'notInstalled');
    expect(app.error, isNull);
    await app.resetRuntime(deleteData: true);
    expect(runtime.resets, 2);
    expect(runtime.deletedData, isTrue);
  });

  test('delete all local data also clears the manual server token and URL', () async {
    SharedPreferences.setMockInitialValues({'manual_url': 'https://example.com'});
    final prefs = await SharedPreferences.getInstance();
    final runtime = _FakeRuntime()..storedToken = 'token';
    final app = AppState(runtime: runtime, prefs: prefs);
    app.manual = true;
    await app.resetRuntime(deleteData: true);
    expect(runtime.clearCalls, 1);
    expect(app.manual, isFalse);
    expect(prefs.getString('manual_url'), isNull);
    expect(prefs.getString('manual_token'), isNull);
  });

  test('voice locale rejects values outside the supported set', () async {
    final app = AppState();
    await app.setVoiceLocale('xx');
    expect(app.voiceLocale, 'system');
    await app.setVoiceLocale('ru');
    expect(app.voiceLocale, 'ru');
  });

  test('voice name rejects control characters and oversized values', () async {
    final app = AppState();
    await app.setVoiceName('  en-us-x  ');
    expect(app.voiceName, 'en-us-x');
    await app.setVoiceName('bad\nname');
    expect(app.voiceName, '');
    await app.setVoiceName('x' * 201);
    expect(app.voiceName, '');
  });

  test('voice offline preference toggles in state', () async {
    final app = AppState();
    expect(app.voiceOffline, isFalse);
    await app.setVoiceOffline(true);
    expect(app.voiceOffline, isTrue);
  });

  test('speech service rejects control characters and oversized values', () async {
    final app = AppState();
    await app.setSpeechService('  com.test/.Recognizer  ');
    expect(app.speechService, 'com.test/.Recognizer');
    await app.setSpeechService('bad\nservice');
    expect(app.speechService, '');
    await app.setSpeechService('x' * 301);
    expect(app.speechService, '');
  });

  test('failed legacy token migration clears plaintext and does not connect', () async {
    SharedPreferences.setMockInitialValues({
      'manual_url': 'https://example.com',
      'manual_token': 'legacy-token',
    });
    final prefs = await SharedPreferences.getInstance();
    final runtime = _FakeRuntime()..saveSucceeds = false;
    final app = AppState(runtime: runtime, prefs: prefs);
    await app.init();
    expect(runtime.saveCalls, 1);
    expect(prefs.getString('manual_token'), isNull);
    expect(app.manual, isTrue);
    expect(app.client, isNull);
    expect(app.error, contains('secure storage'));
  });

  test('connectManual rejects remote cleartext before touching the token vault', () async {
    final runtime = _FakeRuntime();
    final app = AppState(runtime: runtime);
    await expectLater(app.connectManual('http://example.com', 'token'), throwsFormatException);
    await expectLater(app.connectManual('http://user:pass@example.com', 'token'), throwsFormatException);
    expect(runtime.saveCalls, 0);
  });
}
