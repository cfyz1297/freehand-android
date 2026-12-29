import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/chat/chat_screen.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'support/screen_test_helpers.dart';

void main() {
  testWidgets('chat header and error bar react while the chat is at the bottom', (tester) async {
    final app = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'error': 'not found'}, status: 404)),
      overview: overviewJson(),
    );
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's', title: 'Old title', project: 'workspace'),
    );
    chat.state = const SessionState(id: 's', title: 'Old title', cwd: '/w');
    chat.timeline.reset(history: [
      TimelineEvent('user', {'text': 'hi', 'n': 0}),
      TimelineEvent('assistant', {'text': 'hello'}),
    ], state: chat.state);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ChatScreen(
            chat: chat,
            overview: app.overview,
            draftCwd: null,
            onDraftSend: (_, __, ___) async {},
            onProject: (_) {},
            onMenu: () {},
            onSettings: () {},
            onOpenWorkbench: () {},
            onQueryFiles: (_) {},
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('Old title'), findsOneWidget);

    chat.setTitle('Live title');
    await tester.pump();
    expect(find.text('Live title'), findsOneWidget);

    chat.state = const SessionState(id: 's', title: 'Live title', cwd: '/w', busy: true);
    chat.setTitle('Live title');
    await tester.pump();
    expect(find.textContaining('working'), findsOneWidget);

    chat.error = 'stream stopped';
    chat.setTitle('Live title');
    await tester.pump();
    expect(find.textContaining('stream stopped'), findsOneWidget);

    chat.dispose();
  });

  testWidgets('question banner opens the sheet and sends the chosen answer', (tester) async {
    final requests = <http.Request>[];
    final app = connectedApp(
      httpClient: apiMock((request) async {
        requests.add(request);
        if (request.url.path == '/api/sessions/s/answer') return jsonResponse({'ok': true});
        return jsonResponse({'error': 'not found'}, status: 404);
      }),
      overview: overviewJson(),
    );
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's', title: 'Question chat', project: 'workspace'),
    );
    chat.state = const SessionState(
      id: 's',
      title: 'Question chat',
      cwd: '/w',
      questions: [
        QuestionRequest(
          id: 'q1',
          wait: true,
          questions: [
            AgentQuestion(title: 'Which color?', options: ['Red', 'Blue']),
          ],
        ),
      ],
    );
    chat.timeline.reset(history: [
      TimelineEvent('user', {'text': 'hi', 'n': 0}),
      TimelineEvent('assistant', {'text': 'hello'}),
    ], state: chat.state);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ChatScreen(
            chat: chat,
            overview: app.overview,
            draftCwd: null,
            onDraftSend: (_, __, ___) async {},
            onProject: (_) {},
            onMenu: () {},
            onSettings: () {},
            onOpenWorkbench: () {},
            onQueryFiles: (_) {},
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('Which color?'), findsOneWidget);
    await tester.tap(find.text('Which color?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Red'));
    await tester.pump();
    await tester.tap(find.text('Send answer'));
    await tester.pumpAndSettle();

    final answer = requests.singleWhere((r) => r.url.path == '/api/sessions/s/answer');
    expect(answer.body, contains('"id":"q1"'));
    expect(answer.body, contains('"answers":["Red"]'));
    chat.dispose();
  });
}
