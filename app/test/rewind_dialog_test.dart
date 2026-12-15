import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/ui/chat/rewind_dialog.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: child,
    );

Future<RewindDecision?> openDialog(
  WidgetTester tester, {
  required Map<String, dynamic>? preview,
  String? error,
}) async {
  RewindDecision? decision;
  await tester.pumpWidget(wrap(Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () async {
          decision = await showRewindConfirmDialog(context: context, preview: preview, error: error);
        },
        child: const Text('open'),
      ),
    ),
  )));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return decision;
}

void main() {
  testWidgets('conflict requires Revert anyway and returns the force decision', (tester) async {
    RewindDecision? decision;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async {
            decision = await showRewindConfirmDialog(context: context, preview: {
              'files': [
                {'path': 'lib/main.dart', 'conflict': true, 'status': 'M', 'added': 3, 'deleted': 1},
                {'path': 'lib/other.dart', 'status': 'M', 'added': 1, 'deleted': 0},
              ],
            });
          },
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('lib/main.dart'), findsOneWidget);
    expect(find.text('Overwrites your changes'), findsOneWidget);
    expect(find.text('Revert anyway'), findsOneWidget);
    await tester.tap(find.text('Revert anyway'));
    await tester.pumpAndSettle();
    expect(decision, RewindDecision.revertAnyway);
  });

  testWidgets('unchecking file revert sends only the conversation', (tester) async {
    RewindDecision? decision;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async {
            decision = await showRewindConfirmDialog(context: context, preview: {
              'files': [
                {'path': 'a.txt', 'conflict': true},
              ],
            });
          },
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revert file changes'));
    await tester.pump();
    expect(find.text('Revert anyway'), findsNothing);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(decision, RewindDecision.conversationOnly);
  });

  testWidgets('off preview disables revert files and explains why', (tester) async {
    RewindDecision? decision;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async {
            decision = await showRewindConfirmDialog(context: context, preview: {
              'files': [],
              'off': 'No saved file checkpoint for this message.',
            });
          },
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('No saved file checkpoint for this message.'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(decision, RewindDecision.conversationOnly);
  });

  testWidgets('preview failure explains the failure and still lets the server check', (tester) async {
    RewindDecision? decision;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async {
            decision = await showRewindConfirmDialog(context: context, preview: null, error: 'HTTP 404');
          },
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('File preview unavailable'), findsOneWidget);
    expect(find.textContaining('HTTP 404'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(decision, RewindDecision.revertFiles);
  });
}
