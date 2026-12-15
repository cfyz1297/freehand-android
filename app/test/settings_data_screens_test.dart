import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/settings/archived_screen.dart';
import 'package:freehand_app/ui/settings/trash_screen.dart';
import 'package:freehand_app/ui/settings/workspaces_screen.dart';
import 'package:freehand_app/ui/sessions/usage_screen.dart';

import 'support/screen_test_helpers.dart';

Future<void> pumpScreen(WidgetTester tester, AppState app, Widget screen) async {
  await tester.pumpWidget(screenApp(app, screen));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('archived screen lists, restores and deletes conversations', (tester) async {
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/archived':
          if (request.url.queryParameters['no_project'] == '1') return jsonResponse({'hits': []});
          return jsonResponse({
            'hits': [sessionJson(id: 'a1', title: 'Old chat')],
          });
        case '/api/sessions/a1/flag':
        case '/api/sessions/a1/delete':
          return jsonResponse({});
        case '/api/state':
          return jsonResponse(overviewJson(projects: [
            {'path': '/w', 'name': 'workspace', 'sessions': [], 'count': 0},
          ]));
        case '/api/settings':
          return jsonResponse(settingsJson());
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(
      httpClient: client,
      overview: overviewJson(projects: [
        {'path': '/w', 'name': 'workspace', 'sessions': [], 'count': 0},
      ]),
    );
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const ArchivedScreen());
    expect(find.text('Old chat'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Old chat'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Old chat'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Old chat'), findsOneWidget);
  });

  testWidgets('archived screen shows its empty and error states', (tester) async {
    final empty = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'hits': []})),
      overview: overviewJson(projects: [
        {'path': '/w', 'name': 'workspace', 'sessions': [], 'count': 0},
      ]),
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, empty, const ArchivedScreen());
    expect(find.text('Nothing archived'), findsOneWidget);

    final failing = AppState();
    addTearDown(failing.dispose);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screenApp(failing, const ArchivedScreen()));
    await tester.pump();
    await tester.pump();
    expect(find.text('Could not load the archive'), findsOneWidget);
  });

  testWidgets('trash screen restores, purges and handles its empty state', (tester) async {
    var items = <Map<String, Object?>>[
      {'id': 't1', 'title': 'Deleted chat', 'cwd': '/w', 'updated': 1765000000},
    ];
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/trash':
          return jsonResponse({'items': items});
        case '/api/workbench/restore':
          return jsonResponse({});
        case '/api/workbench/purge':
          items = [];
          return jsonResponse({});
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson());
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const TrashScreen());
    expect(find.text('Deleted chat'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Deleted chat'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Deleted chat'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete forever'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Trash is empty'), findsOneWidget);
  });

  testWidgets('trash screen shows its error state without a client', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const TrashScreen());
    expect(find.text('Could not open Trash'), findsOneWidget);
  });

  testWidgets('workspaces screen lists temporary workspaces and removes one', (tester) async {
    var rows = <Map<String, Object?>>[
      {'id': 'ws1', 'bytes': 2048, 'files': 3, 'owners': ['s1', 's2']},
    ];
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/workspaces') {
        return jsonResponse({'items': rows, 'free': 1048576});
      }
      if (request.url.path == '/api/workbench/cleanup') {
        rows = [];
        return jsonResponse({});
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const WorkspacesScreen());
    expect(find.text('ws1'), findsOneWidget);
    expect(find.textContaining('3 files'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('ws1'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump();
    expect(find.text('No temporary workspaces'), findsOneWidget);
  });

  testWidgets('workspaces screen shows its error state without a client', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const WorkspacesScreen());
    expect(find.text('Could not load workspaces'), findsOneWidget);
  });

  testWidgets('usage screen renders sessions with known and unknown costs', (tester) async {
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/usage') {
        return jsonResponse({
          'items': [
            {
              'title': 'First',
              'model': 'gpt-6',
              'cost': '0.125',
              'input': 1200,
              'output': 300,
              'busy': true,
            },
            {
              'title': 'Second',
              'cost': '0.004',
              'cost_known': false,
              'status': 'error',
            },
          ],
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const UsageScreen());
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.textContaining('cost unknown'), findsOneWidget);
    expect(find.textContaining('2 sessions'), findsOneWidget);
  });

  testWidgets('usage screen shows empty and error states', (tester) async {
    final empty = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'items': []})),
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, empty, const UsageScreen());
    expect(find.text('Nothing spent yet'), findsOneWidget);

    final failing = AppState();
    addTearDown(failing.dispose);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpScreen(tester, failing, const UsageScreen());
    expect(find.text('Could not load usage'), findsOneWidget);
  });
}
