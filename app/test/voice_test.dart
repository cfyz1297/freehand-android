import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/voice.dart';

void main() {
  test('speechText skips code blocks, tables and URLs', () {
    const md = '''
Hello **world**.

```dart
void main() {}
```

| a | b |
|---|---|
| 1 | 2 |

Read https://example.com/page and [the docs](https://example.com/docs).
''';
    final speech = speechText(md);
    expect(speech, contains('Hello world.'));
    expect(speech, contains('the docs'));
    expect(speech, isNot(contains('void main')));
    expect(speech, isNot(contains('example.com')));
    expect(speech, isNot(contains('|')));
    expect(speech, isNot(contains('*')));
  });

  test('speechText strips inline code and list markers but keeps the words', () {
    const md = '- run `ls -la`\n1. check the logs\n## Notes';
    final speech = speechText(md);
    expect(speech, contains('run'));
    expect(speech, contains('check the logs'));
    expect(speech, contains('Notes'));
    expect(speech, isNot(contains('ls -la')));
    expect(speech, isNot(contains('`')));
    expect(speech, isNot(contains('##')));
  });

  test('speechText returns an empty string for content that is only code', () {
    expect(speechText('```python\nprint(1)\n```'), isEmpty);
  });

  testWidgets('Voice.speak sends filtered text and the selected language', (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('io.github.cfyz1297.freehand/voice');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await Voice.speak('**hello** `code`', locale: 'ru');
    expect(calls, hasLength(1));
    expect(calls.single.method, 'speak');
    expect(calls.single.arguments, {'text': 'hello', 'locale': 'ru', 'voice': ''});
    await Voice.speak('hi', voice: 'en-us-x');
    expect((calls.last.arguments as Map)['voice'], 'en-us-x');
    await Voice.speak('hi');
    expect((calls.last.arguments as Map)['locale'], '');
    await Voice.speak('```only code```', locale: 'en');
    expect(calls, hasLength(3));
  });

  testWidgets('Voice.voices reads the native list and drops malformed entries', (tester) async {
    const channel = MethodChannel('io.github.cfyz1297.freehand/voice');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'voices') {
        return [
          {'name': 'en-us-1', 'locale': 'en-US', 'local': true},
          {'name': 'ru-ru-1', 'locale': 'ru-RU', 'local': false},
          {'locale': 'xx-XX'},
        ];
      }
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final voices = await Voice.voices();
    expect(voices.map((v) => v.name), ['en-us-1', 'ru-ru-1']);
    expect(voices.first.local, isTrue);
    expect(voices.last.local, isFalse);
  });

  testWidgets('Voice.listen passes the recognition language and offline preference', (tester) async {
    const channel = MethodChannel('io.github.cfyz1297.freehand/speech');
    MethodCall? seen;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return 'hello';
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final text = await Voice.listen(locale: 'ru', preferOffline: true);
    expect(text, 'hello');
    expect(seen?.method, 'listen');
    expect(seen?.arguments, {'locale': 'ru', 'preferOffline': true, 'service': ''});
    await Voice.listen();
    expect((seen?.arguments as Map)['locale'], '');
    expect((seen?.arguments as Map)['preferOffline'], isFalse);
    expect((seen?.arguments as Map)['service'], '');
  });

  testWidgets('Voice.speechServices reads installed recognition services', (tester) async {
    const channel = MethodChannel('io.github.cfyz1297.freehand/speech');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'services') {
        return [
          {'id': 'com.test/.Recognizer', 'label': 'Test recognizer', 'package': 'com.test'},
          {'id': '', 'label': 'Broken', 'package': 'bad'},
        ];
      }
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final services = await Voice.speechServices();
    expect(services, hasLength(1));
    expect(services.single.label, 'Test recognizer');
    expect(services.single.id, 'com.test/.Recognizer');
  });
}
