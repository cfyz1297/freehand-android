import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/ui/chat/composer.dart';
import 'package:freehand_app/ui/chat/message_view.dart';
import 'package:freehand_app/ui/chat/welcome_view.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('welcome shows the brand and fills a suggestion', (tester) async {
    String? suggestion;
    await tester.pumpWidget(wrap(WelcomeView(
      projectName: 'workspace',
      onSuggestion: (value) => suggestion = value,
      onProjectTap: () {},
      onSignIn: () {},
      signedIn: true,
      ready: true,
    )));
    expect(find.text('Freehand'), findsOneWidget);
    expect(find.text('Give the model a freehand!'), findsOneWidget);
    await tester.tap(find.text('Explain this project'));
    await tester.pump();
    expect(suggestion, contains('codebase'));
  });

  testWidgets('composer sends the typed text and clears', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    String? sent;
    String? mode;
    await tester.pumpWidget(wrap(Composer(
      controller: controller,
      focusNode: focus,
      onSend: (text, m) async {
        sent = text;
        mode = m;
      },
      onStop: () {},
      busy: false,
      model: 'gpt-6',
      effort: 'high',
      projectName: 'workspace',
      onModelTap: () {},
      onProjectTap: () {},
      onAttach: () {},
    )));
    await tester.enterText(find.byType(TextField), 'fix the test');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    expect(sent, 'fix the test');
    expect(mode, 'steer');
    expect(controller.text, isEmpty);
  });

  testWidgets('assistant message renders markdown code blocks', (tester) async {
    final entry = AssistantEntry(1, text: 'Hello **world**\n\n```dart\nvoid main() {}\n```', streaming: false);
    await tester.pumpWidget(wrap(SingleChildScrollView(child: AssistantMessage(entry: entry))));
    await tester.pump();
    expect(find.textContaining('Hello'), findsOneWidget);
    expect(find.textContaining('void main'), findsOneWidget);
  });

  testWidgets('activity expands to reveal a running command', (tester) async {
    final tool = ToolEntry(1, name: 'bash', args: {'command': 'ls -la'}, running: false, output: 'a.txt')
      ..finishedAt = DateTime.now();
    await tester.pumpWidget(wrap(SingleChildScrollView(child: ActivityBlock(entries: [tool]))));
    expect(find.textContaining('ls -la'), findsWidgets);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ls -la').last);
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsOneWidget);
  });

  testWidgets('composer swaps send for stop while busy', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    var stopped = false;
    await tester.pumpWidget(wrap(Composer(
      controller: controller,
      focusNode: focus,
      onSend: (_, __) async {},
      onStop: () => stopped = true,
      busy: true,
      model: 'gpt-6',
      effort: 'high',
      projectName: 'workspace',
      onModelTap: () {},
      onProjectTap: () {},
      onAttach: () {},
    )));
    await tester.tap(find.byIcon(Icons.stop_rounded));
    expect(stopped, isTrue);
  });

  testWidgets('composer keeps the draft when sending fails', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    await tester.pumpWidget(wrap(Composer(
      controller: controller,
      focusNode: focus,
      onSend: (_, __) async => throw StateError('network down'),
      onStop: () {},
      busy: false,
      model: 'gpt-6',
      effort: 'high',
      projectName: 'workspace',
      onModelTap: () {},
      onProjectTap: () {},
      onAttach: () {},
    )));
    await tester.enterText(find.byType(TextField), 'keep me');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    expect(controller.text, 'keep me');
  });

  testWidgets('composer ignores a second send while the first is in flight', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    final gate = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(wrap(Composer(
      controller: controller,
      focusNode: focus,
      onSend: (_, __) async {
        calls++;
        await gate.future;
      },
      onStop: () {},
      busy: false,
      model: 'gpt-5',
      effort: 'high',
      projectName: 'workspace',
      onModelTap: () {},
      onProjectTap: () {},
      onAttach: () {},
    )));
    await tester.enterText(find.byType(TextField), 'send once');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    expect(calls, 1);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(controller.text, isEmpty);
  });
}
