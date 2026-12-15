import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/ui/chat/composer.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(body: child),
    );

Composer composer({
  required TextEditingController controller,
  required FocusNode focus,
  List<SlashCommand> commands = const [],
  List<String> files = const [],
  VoidCallback? onStop,
}) =>
    Composer(
      controller: controller,
      focusNode: focus,
      onSend: (_, __) async {},
      onStop: onStop ?? () {},
      busy: false,
      model: 'gpt-6',
      effort: 'high',
      projectName: 'workspace',
      onModelTap: () {},
      onProjectTap: () {},
      onAttach: () {},
      commands: commands,
      files: files,
    );

void main() {
  testWidgets('slash palette moves selection with arrows and inserts with Enter', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(wrap(composer(
      controller: controller,
      focus: focus,
      commands: const [
        SlashCommand(name: 'alpha', description: 'First'),
        SlashCommand(name: 'beta', description: 'Second'),
      ],
    )));
    await tester.enterText(find.byType(TextField), '/');
    await tester.pump();
    expect(find.text('/alpha'), findsOneWidget);
    expect(find.text('/beta'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(controller.text, '/beta ');
    expect(find.text('/beta'), findsNothing);
  });

  testWidgets('at picker inserts the selected file with Tab', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(wrap(composer(
      controller: controller,
      focus: focus,
      files: const ['file.dart', 'lib/other.dart'],
    )));
    await tester.enterText(find.byType(TextField), '@fi');
    await tester.pump();
    expect(find.text('file.dart'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(controller.text, '@file.dart ');
    expect(find.text('file.dart'), findsNothing);
  });

  testWidgets('Escape closes the picker before stopping the turn', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    var stopped = 0;
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(wrap(composer(
      controller: controller,
      focus: focus,
      commands: const [SlashCommand(name: 'alpha', description: 'First')],
      onStop: () => stopped++,
    )));
    await tester.enterText(find.byType(TextField), '/');
    await tester.pump();
    expect(find.text('/alpha'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('/alpha'), findsNothing);
    expect(stopped, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 20));
    expect(stopped, 1);
  });

  testWidgets('holding attach opens the full-screen draft editor', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(wrap(composer(controller: controller, focus: focus)));
    await tester.enterText(find.byType(TextField), 'short');
    await tester.pump();
    await tester.longPress(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'a much longer draft');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(controller.text, 'a much longer draft');
  });
}
