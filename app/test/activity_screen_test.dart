import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/ui/sessions/activity_screen.dart';

import 'support/screen_test_helpers.dart';

void main() {
  testWidgets('activity screen lists running and recent sessions and returns a selected one', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      if (request.url.path == '/api/state') {
        return jsonResponse(overviewJson(projects: [
          {
            'path': '/w',
            'name': 'w',
            'sessions': [
              sessionJson(id: 'a', title: 'Running chat', busy: true),
              sessionJson(id: 'b', title: 'Old chat'),
            ],
            'count': 2,
          },
        ]));
      }
      if (request.url.path == '/api/settings') return jsonResponse(settingsJson());
      if (request.url.path == '/api/models') return jsonResponse(modelsReplyJson());
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(
      httpClient: client,
      overview: overviewJson(projects: [
        {
          'path': '/w',
          'name': 'w',
          'sessions': [
            sessionJson(id: 'a', title: 'Running chat', busy: true),
            sessionJson(id: 'b', title: 'Old chat'),
          ],
          'count': 2,
        },
      ]),
    );
    addTearDown(app.dispose);
    SessionRow? selected;
    await tester.pumpWidget(screenApp(
      app,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                selected = await Navigator.of(context).push<SessionRow>(
                  MaterialPageRoute(builder: (_) => const ActivityScreen()),
                );
              },
              child: const Text('open activity'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open activity'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('RUNNING'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('Running chat'), findsWidgets);
    expect(find.textContaining('working now'), findsWidgets);
    expect(find.text('Old chat'), findsOneWidget);

    await tester.tap(find.text('Old chat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(selected, isNotNull);
    expect(selected!.id, 'b');
  });

  testWidgets('activity screen shows empty state and refreshes', (tester) async {
    var stateRequests = 0;
    final client = apiMock((request) async {
      if (request.url.path == '/api/state') {
        stateRequests++;
        return jsonResponse(overviewJson());
      }
      if (request.url.path == '/api/settings') return jsonResponse(settingsJson());
      if (request.url.path == '/api/models') return jsonResponse(modelsReplyJson());
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await tester.pumpWidget(screenApp(app, const ActivityScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Nothing is running'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(stateRequests, 1);
  });

  testWidgets('activity screen shows conversations waiting for an answer', (tester) async {
    final app = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'error': 'not found'}, status: 404)),
      overview: overviewJson(projects: [
        {
          'path': '/w',
          'name': 'w',
          'sessions': [
            sessionJson(id: 'q', title: 'Question chat', busy: true, questionCount: 2),
          ],
          'count': 1,
        },
      ]),
    );
    addTearDown(app.dispose);
    await tester.pumpWidget(screenApp(app, const ActivityScreen()));
    await tester.pumpAndSettle();
    expect(find.text('WAITING FOR ANSWER'), findsOneWidget);
    expect(find.text('Question chat'), findsWidgets);
    expect(find.textContaining('waiting for your answer'), findsWidgets);
    expect(find.text('2'), findsWidgets);
    expect(find.text('Nothing is running'), findsNothing);
  });
}
