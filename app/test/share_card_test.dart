import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/share_card.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/ui/chat/message_view.dart';
import 'package:freehand_app/ui/chat/share_card.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  test('share redaction masks secrets, local paths and URL query values', () {
    final out = redactShareText(
      'sk-ab\u200Bcdefghijkl '
      'Bearer secret123 token=abc https://user:pass@example.com/root/path?sig=URLSECRET '
      '/root/workspace /storage/emulated/0/DCIM/a.png /sdcard/x file:///home/alice/app '
      'cwd:/root/project path:/home/alice/work ~/project C:\\Users\\alice\\work '
      '/tmp/file /opt/freehand /var/log /proc/1 /Users/alice/work sk-abcdefghijklmnop',
    );
    expect(out, isNot(contains('secret123')));
    expect(out, isNot(contains('abc')));
    expect(out, isNot(contains('URLSECRET')));
    expect(out, isNot(contains('/root/workspace')));
    expect(out, isNot(contains('/root/project')));
    expect(out, isNot(contains('/storage/emulated/0')));
    expect(out, isNot(contains('/sdcard/x')));
    expect(out, isNot(contains('/home/alice')));
    expect(out, isNot(contains('/tmp/file')));
    expect(out, isNot(contains('/opt/freehand')));
    expect(out, isNot(contains('/var/log')));
    expect(out, isNot(contains('/proc/1')));
    expect(out, isNot(contains('/Users/alice')));
    expect(out, isNot(contains('/etc/passwd')));
    expect(out, isNot(contains('/usr/bin')));
    expect(out, isNot(contains('/lib/x')));
    expect(out, isNot(contains('/boot/x')));
    expect(out, isNot(contains('C:\\Users')));
    expect(out, isNot(contains('sk-abcdefghijklmnop')));
    expect(out, isNot(contains('cdefghijkl')));
    expect(out, contains('https://[redacted]@example.com/root/path?[redacted]'));
    expect(out, contains('~'));
  });

  test('share redaction handles uppercase schemes and parentheses in query', () {
    final out = redactShareText('HTTPS://example.com/?sig=(SECRET) and https://example.com/path).');
    expect(out, isNot(contains('SECRET')));
    expect(out, contains('HTTPS://example.com/?[redacted]'));
    expect(out, contains('https://example.com/path).'));
  });

  test('share redaction keeps public URLs without secrets', () {
    expect(redactShareText('https://example.com/root/path'), 'https://example.com/root/path');
  });

  test('obfuscated secrets are normalized and the answer becomes plain text', () {
    for (final raw in [
      'sk-ab&#99;defghijkl',
      'sk-ab**c**defghijkl',
      'sk-ab***c***defghijkl',
      'sk-ab&#X63;defghijkl',
      'sk-ab&#xFE00;cdefghijkl',
      r'token\=hunter2',
      'ghp_ab**c**defghijk',
      '[sk-ab](https://x)cdefghijkl',
      r'password\:hunter2',
      r'sk-ab$c$defghijkl',
      'sk-ab&#8203;cdefghijkl',
      'sk-ab<!--x-->cdefghijkl',
      'sk-ab<!DOCTYPE x>cdefghijkl',
      'sk-ab&#x85;cdefghijkl',
      'sk-ab`c`defghijkl',
      r'sk-ab\-cdefghijkl',
      'sk-ab&#x63;defghijkl',
    ]) {
      final content = ShareCardContent.fromConversation(answer: raw);
      expect(content.plainAnswer, isTrue, reason: raw);
      expect(content.answer, isNot(contains('cdefghijkl')), reason: raw);
      if (raw.contains('hunter2')) expect(content.answer, isNot(contains('hunter2')), reason: raw);
      if (raw.contains('ghp_')) expect(content.answer, isNot(contains('defghijk')), reason: raw);
    }
    expect(ShareCardContent.fromConversation(answer: 'Hello **world**').plainAnswer, isFalse);
  });

  test('share text clamp keeps whole Unicode characters and appends an ellipsis', () {
    expect(clampShareCardText('abc', maxChars: 3), 'abc');
    expect(clampShareCardText('abcd', maxChars: 3), 'abc…');
    expect(clampShareCardText('😀😀😀', maxChars: 2), '😀😀…');
    expect(clampShareCardText('abc', maxChars: 0), '');
    final manyLines = List.generate(100, (i) => 'line $i').join('\n');
    final linesOut = clampShareCardText(manyLines);
    expect(linesOut.split('\n').length, maxShareCardLines);
    expect(linesOut.endsWith('…'), isTrue);
  });

  test('share content redacts and clamps the answer', () {
    final content = ShareCardContent.fromConversation(
      title: '  title  ',
      question: 'question',
      answer: 'token=secret ${'a' * 7000}',
      model: 'model-x',
    );
    expect(content.title, 'title');
    expect(content.question, 'question');
    expect(content.model, 'model-x');
    expect(content.answer, isNot(contains('secret')));
    expect(content.answer.runes.length, maxShareCardChars + 1);
    expect(content.answer.endsWith('…'), isTrue);
    expect(content.plainAnswer, isTrue);
    expect(ShareCardContent.fromConversation(answer: 'short').plainAnswer, isFalse);
    final manyLines = ShareCardContent.fromConversation(answer: List.generate(100, (i) => 'line $i').join('\n'));
    expect(manyLines.plainAnswer, isTrue);
    final hugeMeta = ShareCardContent.fromConversation(
      title: 't' * 1000,
      question: 'q' * 5000,
      model: 'm' * 1000,
      answer: 'ok',
    );
    expect(hugeMeta.title.runes.length, lessThanOrEqualTo(201));
    expect(hugeMeta.question.runes.length, lessThanOrEqualTo(1001));
    expect(hugeMeta.model.runes.length, lessThanOrEqualTo(101));
  });

  test('card capture ratio is bounded and rejects too-tall cards', () {
    expect(shareCardPixelRatio(360, 1000), 2.0);
    expect(shareCardPixelRatio(360, 3000), 1.5);
    expect(shareCardPixelRatio(2000, 3000), lessThan(1.5));
    expect(() => shareCardPixelRatio(360, 7000), throwsStateError);
    expect(() => shareCardPixelRatio(0, 100), throwsStateError);
  });

  testWidgets('share card renders branding, question, math and a safe image placeholder', (tester) async {
    final content = ShareCardContent.fromConversation(
      title: 'Card title',
      question: 'Question with token=TOPSECRET',
      answer: 'Answer **bold** with \$x^2\$\n\n![x](https://attacker.example/leak.png)\n\n![](https://attacker.example/private?sig=SECRETURL)',
      model: 'model-x',
      at: DateTime(2026, 12, 15),
    );
    await tester.pumpWidget(wrap(SingleChildScrollView(child: ShareCard(content: content))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Freehand'), findsOneWidget);
    expect(find.textContaining('Question with'), findsOneWidget);
    expect(find.textContaining('Answer'), findsOneWidget);
    expect(find.textContaining('bold'), findsOneWidget);
    expect(find.text('model-x'), findsOneWidget);
    expect(find.textContaining('TOPSECRET'), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.image_outlined), findsNWidgets(2));
    expect(find.textContaining('SECRETURL'), findsNothing);
    expect(find.textContaining('attacker.example'), findsNothing);
  });


  testWidgets('truncated answers render as plain text to avoid broken markdown', (tester) async {
    final content = ShareCardContent.fromConversation(
      answer: '```dart\n${List.generate(100, (i) => 'line $i').join('\n')}',
    );
    expect(content.plainAnswer, isTrue);
    await tester.pumpWidget(wrap(SingleChildScrollView(child: ShareCard(content: content))));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(MarkdownBody), findsNothing);
    expect(find.textContaining('line 0'), findsOneWidget);
    expect(tester.getSize(find.byType(ShareCard)).height, lessThan(3000));
  });

  testWidgets('dark share template uses the dark card theme', (tester) async {
    final content = ShareCardContent.fromConversation(answer: 'Dark card.');
    await tester.pumpWidget(wrap(ShareCard(content: content, template: ShareCardTemplate.dark)));
    await tester.pumpAndSettle();
    final theme = tester.widget<Theme>(find.descendant(of: find.byType(ShareCard), matching: find.byType(Theme)));
    expect(theme.data.brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('assistant share action calls the callback', (tester) async {
    var shared = false;
    await tester.pumpWidget(wrap(SingleChildScrollView(
      child: AssistantMessage(
        entry: AssistantEntry(1, text: 'Hello **world**', streaming: false),
        onCopy: () {},
        onQuote: () {},
        onSpeak: () {},
        onRegenerate: () {},
        onShare: () => shared = true,
      ),
    )));
    await tester.tap(find.text('Share'));
    await tester.pump();
    expect(shared, isTrue);
  });

  testWidgets('share dialog switches template and sends PNG bytes', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Uint8List? bytes;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: FilledButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => ShareCardDialog(
              content: ShareCardContent.fromConversation(
                title: 'Test card',
                question: 'Why?',
                answer: 'Because **it works**.',
                model: 'model-x',
                at: DateTime(2026, 12, 15),
              ),
              onShare: (data) async => bytes = data,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Share card'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share image'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(bytes, isNotNull);
    expect(bytes!, isNotEmpty);
    expect(find.text('Share card'), findsNothing);
  });

  testWidgets('share dialog blocks dismiss while sharing and pops only the dialog', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gate = Completer<void>();
    Uint8List? bytes;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: FilledButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => ShareCardDialog(
              content: ShareCardContent.fromConversation(answer: 'Short answer.'),
              onShare: (data) {
                bytes = data;
                return gate.future;
              },
            ),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share image'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(bytes, isNotNull);
    expect(find.text('Share card'), findsOneWidget);
    final close = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.close_rounded));
    expect(close.onPressed, isNull);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Share card'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Share card'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('share dialog shows a generic error when sharing fails', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: FilledButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => ShareCardDialog(
              content: ShareCardContent.fromConversation(answer: 'Short answer.'),
              onShare: (_) async => throw StateError('share failed'),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share image'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(find.text('Share card'), findsOneWidget);
    expect(find.textContaining('Could not create the image'), findsOneWidget);
    expect(find.textContaining('share failed'), findsNothing);
  });

  testWidgets('production share dialog cannot be dismissed by a barrier tap', (tester) async {
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: FilledButton(
          onPressed: () => showShareCardDialog(
            context,
            content: ShareCardContent.fromConversation(answer: 'Short answer.'),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Share card'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Share card'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Share card'), findsNothing);
  });
}
