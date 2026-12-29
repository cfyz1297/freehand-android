import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/ui/chat/question_card.dart';
import 'package:freehand_app/ui/chat/message_view.dart';

Widget wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

const request = QuestionRequest(
  id: 'q1',
  wait: true,
  questions: [
    AgentQuestion(title: 'Which color?', options: ['Red', 'Blue']),
    AgentQuestion(title: 'Anything else?'),
  ],
);

void main() {
  test(
    'SessionState parses pending questions and session rows parse question_count',
    () {
      final state = SessionState.fromJson({
      'id': 's',
      'cwd': '/w',
      'connection': 'conn2',
        'questions': [
          {
            'id': 'q1',
            'wait': true,
            'questions': [
              {
                'title': 'Which color?',
                'options': ['Red', 'Blue'],
              },
            ],
          },
          {'id': 'bad', 'questions': []},
        ],
      });
      expect(state.questions.single.id, 'q1');
      expect(state.questions.single.wait, isTrue);
    expect(state.questions.single.questions.single.options, ['Red', 'Blue']);
    expect(state.connection, 'conn2');

      final row = SessionRow.fromJson({
        'id': 's',
        'title': 'T',
        'question_count': 2,
      });
      expect(row.questionCount, 2);
    },
  );

  test('questions_changed updates the timeline state', () {
    final timeline = ChatTimeline();
    timeline.apply(
      TimelineEvent('questions_changed', {
        'state': {
          'id': 's',
          'cwd': '/w',
          'questions': [
            {
              'id': 'q1',
              'questions': [
                {'title': 'Ready?'},
              ],
            },
          ],
        },
      }),
    );
    expect(timeline.state!.questions.single.questions.single.title, 'Ready?');
  });

  testWidgets('question sheet sends selected option and free text', (
    tester,
  ) async {
    List<String>? sent;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => QuestionSheet(
                request: request,
                onAnswer: (answers) async => sent = answers,
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('1. Which color?'), findsOneWidget);

    await tester.tap(find.text('Red'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), 'Nothing else');
    await tester.pump();
    await tester.tap(find.text('Send answer'));
    await tester.pumpAndSettle();

    expect(sent, ['Red', 'Nothing else']);
  });

  testWidgets('question sheet Skip sends null', (tester) async {
    List<String>? sent = const [];
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => QuestionSheet(
                request: request,
                onAnswer: (answers) async => sent = answers,
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(sent, isNull);
  });

  testWidgets('question tool card shows the asked question', (tester) async {
    final entry = ToolEntry(
      1,
      name: 'request_user_input',
      args: {
        'questions': [
          {'title': 'Which color?'}
        ],
      },
      output: 'Sent to the conversation',
      running: false,
    );
    await tester.pumpWidget(wrap(ToolCard(entry: entry)));
    expect(find.text('Which color?'), findsOneWidget);
    expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);
  });
}
