import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'test.freehand.runtime';
  const channel = MethodChannel(channelName);
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('status maps native payload', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'status');
      return {
        'phase': 'running',
        'progress': 1,
        'message': 'ready',
        'url': 'http://127.0.0.1:1',
        'token': 't',
        'version': '0.1.5',
        'installed': true,
      };
    });
    final status = await RuntimeBridge(channel: channel).status();
    expect(status.phase, 'running');
    expect(status.running, isTrue);
    expect(status.installed, isTrue);
    expect(status.version, '0.1.5');
  });

  test('status falls back to idle without native runtime and maps native errors', () async {
    final missing = await RuntimeBridge(channel: const MethodChannel('test.freehand.missing')).status();
    expect(missing, RuntimeStatus.idle);

    const failing = MethodChannel('test.freehand.failing');
    messenger.setMockMethodCallHandler(failing, (_) async => throw PlatformException(code: 'no', message: 'boom'));
    addTearDown(() => messenger.setMockMethodCallHandler(failing, null));
    final failed = await RuntimeBridge(channel: failing).status();
    expect(failed.phase, 'error');
    expect(failed.error, 'boom');
  });

  test('lifecycle calls forward to native methods', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'reset') return {'phase': 'notInstalled'};
      return {'phase': 'running', 'url': 'http://127.0.0.1:1', 'token': 't'};
    });
    final bridge = RuntimeBridge(channel: channel);
    expect((await bridge.install()).phase, 'running');
    expect((await bridge.start()).phase, 'running');
    expect((await bridge.stop()).phase, 'running');
    expect((await bridge.restart()).phase, 'running');
    expect((await bridge.resetRuntime(deleteData: true)).phase, 'notInstalled');
    expect(calls.map((c) => c.method), ['install', 'start', 'stop', 'restart', 'reset']);
    expect((calls.last.arguments as Map)['deleteData'], isTrue);
  });

  test('reset handles unavailable and failed native controls', () async {
    final missing = await RuntimeBridge(channel: const MethodChannel('test.freehand.missing')).resetRuntime();
    expect(missing.phase, 'error');
    expect(missing.error, contains('unavailable'));

    const failing = MethodChannel('test.freehand.failing');
    messenger.setMockMethodCallHandler(failing, (_) async => throw PlatformException(code: 'no'));
    addTearDown(() => messenger.setMockMethodCallHandler(failing, null));
    final failed = await RuntimeBridge(channel: failing).resetRuntime();
    expect(failed.phase, 'error');
    expect(failed.error, 'Could not reset the runtime');
  });

  test('storage, logs and token vault map failures to safe defaults', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'setPhoneStorage':
        case 'openLogs':
        case 'clearToken':
          return null;
        case 'logs':
          return 'line one';
        case 'saveToken':
          return true;
        case 'loadToken':
          return 'token-value';
      }
      return null;
    });
    final bridge = RuntimeBridge(channel: channel);
    await bridge.setPhoneStorage(true);
    await bridge.openLogs();
    expect(await bridge.logs(), 'line one');
    expect(await bridge.saveToken('new'), isTrue);
    expect(await bridge.loadToken(), 'token-value');
    await bridge.clearToken();
    expect((calls.first.arguments as Map)['enabled'], isTrue);
    expect(calls.last.method, 'clearToken');

    final missingBridge = RuntimeBridge(channel: const MethodChannel('test.freehand.missing.vault'));
    await expectLater(missingBridge.logs(), throwsA(isA<MissingPluginException>()));
    expect(await missingBridge.saveToken('x'), isFalse);
    expect(await missingBridge.loadToken(), isNull);
    await missingBridge.clearToken();
  });

  test('PlatformException on vault is handled without throwing', () async {
    const failing = MethodChannel('test.freehand.vault');
    messenger.setMockMethodCallHandler(failing, (_) async => throw PlatformException(code: 'vault'));
    addTearDown(() => messenger.setMockMethodCallHandler(failing, null));
    final bridge = RuntimeBridge(channel: failing);
    expect(await bridge.saveToken('x'), isFalse);
    expect(await bridge.loadToken(), isNull);
    await bridge.clearToken();
  });
}

