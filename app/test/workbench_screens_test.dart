import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/workbench/git_panel.dart';
import 'package:freehand_app/ui/workbench/terminal_panel.dart';
import 'package:freehand_app/ui/workbench/workbench_sheet.dart';

import 'support/screen_test_helpers.dart';

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

Future<void> openWorkbench(WidgetTester tester, ChatController chat) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showWorkbenchSheet(context, chat: chat),
            child: const Text('open workbench'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open workbench'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('workbench files tab browses directories and previews files', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/files':
          if (request.url.queryParameters['path'] == '/w/src') {
            return jsonResponse({
              'root': '/w',
              'folder': '/w/src',
              'items': [
                {'name': 'main.dart', 'path': '/w/src/main.dart', 'directory': false, 'bytes': 120},
              ],
            });
          }
          return jsonResponse({
            'root': '/w',
            'folder': '/w',
            'items': [
              {'name': 'src', 'path': '/w/src', 'directory': true, 'bytes': 0},
              {'name': 'notes.md', 'path': '/w/notes.md', 'directory': false, 'bytes': 100},
              {'name': 'data.json', 'path': '/w/data.json', 'directory': false, 'bytes': 200},
              {'name': 'blob.bin', 'path': '/w/blob.bin', 'directory': false, 'bytes': 300},
              {'name': 'image.png', 'path': '/w/image.png', 'directory': false, 'bytes': 400},
              {'name': 'README', 'path': '/w/README', 'directory': false, 'bytes': 20},
            ],
          });
        case '/api/sessions/s1/file-preview':
          switch (request.url.queryParameters['path']) {
            case '/w/notes.md':
              return jsonResponse({
                'kind': 'text',
                'text': '# Notes',
                'preview_url': 'https://example.com/preview',
              });
            case '/w/data.json':
              return jsonResponse({
                'kind': 'csv',
                'rows': [
                  ['a', 'b'],
                  ['1', '2'],
                ],
              });
            default:
              return jsonResponse({'kind': 'binary'});
          }
        case '/api/sessions/s1/changes':
          return jsonResponse({
            'files': [
              {'path': 'a.txt', 'status': 'M'},
              {'path': 'b.txt', 'status': 'A'},
            ],
            'patch': 'diff --git a/a.txt b/a.txt\n@@ -1 +1 @@\n-old\n+new\n\nindex 123',
          });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
      cwd: '/w',
    );
    addTearDown(chat.dispose);
    await openWorkbench(tester, chat);
    expect(find.text('Workbench'), findsOneWidget);
    expect(find.text('src'), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);
    expect(find.text('README'), findsOneWidget);

    await tester.tap(find.text('src'));
    await tester.pumpAndSettle();
    expect(find.text('main.dart'), findsOneWidget);
    await tester.tap(find.byTooltip('Up'));
    await tester.pumpAndSettle();
    expect(find.text('notes.md'), findsOneWidget);

    await tester.tap(find.text('notes.md'));
    await tester.pumpAndSettle();
    expect(find.text('# Notes'), findsOneWidget);
    expect(find.byTooltip('Open in browser'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('data.json'));
    await tester.pumpAndSettle();
    expect(find.textContaining('a\tb'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('blob.bin'));
    await tester.pumpAndSettle();
    expect(find.textContaining('binary preview is not available'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.refresh_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Changes'));
    await tester.pumpAndSettle();
    expect(find.text('2 files'), findsOneWidget);
    expect(find.textContaining('+new'), findsOneWidget);
  });

  testWidgets('workbench files and changes tabs show empty and error states', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/files') {
        return jsonResponse({'root': '/w', 'folder': '/w', 'items': []});
      }
      if (request.url.path == '/api/sessions/s1/changes') {
        return jsonResponse({'files': [], 'patch': ''});
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    addTearDown(chat.dispose);
    await openWorkbench(tester, chat);
    expect(find.text('This folder is empty'), findsOneWidget);
    await tester.tap(find.text('Changes'));
    await tester.pumpAndSettle();
    expect(find.text('No changes yet'), findsOneWidget);
  });

  testWidgets('git panel switches branches, shows diff, stages, commits and removes worktrees', (tester) async {
    useLargeScreen(tester);
    var status = {
      'root': '/w',
      'branch': 'main',
      'branches': ['main', 'dev'],
      'upstream': 'origin/main',
      'ahead': 1,
      'behind': 2,
      'files': [
        {'path': 'a.txt', 'status': 'M', 'staged': false},
        {'path': 'b.txt', 'status': 'A', 'staged': true},
      ],
      'worktrees': [
        {'worktree': '/w', 'branch': 'main'},
        {'worktree': '/tmp/wt', 'branch': 'feature'},
      ],
      'log': 'abc123\t2026-01-01\tFix login\ndef456\t2026-01-02\tSecond commit',
    };
    final actions = <String>[];
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/git-diff') {
        return jsonResponse({
          'patch': 'diff --git a/a.txt b/a.txt\n+added\n-removed\n@@ -1 +1 @@',
          'cut': true,
        });
      }
      if (request.url.path != '/api/workbench/git') {
        return jsonResponse({'error': 'not found'}, status: 404);
      }
      if (request.method == 'GET') return jsonResponse(status);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final action = '${body['action']}';
      actions.add(action);
      if (action == 'switch') {
        status = {...status, 'branch': body['branch']};
      }
      if (action == 'worktree-add') return jsonResponse({'path': '/tmp/wt2'});
      return jsonResponse({});
    });
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    addTearDown(chat.dispose);
    await tester.pumpWidget(wrap(Scaffold(body: GitPanel(chat: chat))));
    await tester.pumpAndSettle();
    expect(find.text('main'), findsOneWidget);
    expect(find.text('2 changed files'), findsOneWidget);
    expect(find.text('a.txt'), findsOneWidget);
    expect(find.text('↑1 ↓2'), findsOneWidget);
    expect(find.text('feature'), findsOneWidget);
    expect(find.textContaining('Fix login'), findsOneWidget);

    await tester.tap(find.text('main'));
    await tester.pumpAndSettle();
    expect(find.text('Branches'), findsOneWidget);
    await tester.tap(find.text('dev'));
    await tester.pumpAndSettle();
    expect(actions.last, 'switch');
    expect(find.text('dev'), findsOneWidget);

    await tester.tap(find.text('dev'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New branch'));
    await tester.pumpAndSettle();
    expect(find.text('Create'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'feature-2');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(actions.last, 'branch');

    await tester.tap(find.text('dev'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New worktree'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wt2');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(actions.last, 'worktree-add');
    expect(find.textContaining('/tmp/wt2'), findsOneWidget);

    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('diff --git'), findsOneWidget);
    expect(find.text('Diff is truncated.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.radio_button_unchecked_rounded));
    await tester.pumpAndSettle();
    expect(actions.last, 'stage');

    await tester.tap(find.text('Commit all changes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Commit message');
    await tester.tap(find.text('Commit'));
    await tester.pumpAndSettle();
    expect(actions.last, 'commit-all');

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Remove worktree?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(actions.last, 'worktree-remove');

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fetch'));
    await tester.pumpAndSettle();
    expect(find.text('fetch?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(actions.last, 'fetch');
  });

  testWidgets('git panel shows a non-repository state on API failure', (tester) async {
    final client = apiMock((request) async => jsonResponse({'error': 'not git'}, status: 500));
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    addTearDown(chat.dispose);
    await tester.pumpWidget(wrap(Scaffold(body: GitPanel(chat: chat))));
    await tester.pumpAndSettle();
    expect(find.text('Not a git repository'), findsOneWidget);
  });

  testWidgets('terminal panel runs scripts, sends keys and polls output', (tester) async {
    useLargeScreen(tester);
    var polls = 0;
    final actions = <String>[];
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/scripts') {
        return jsonResponse({
          'items': [
            {'name': 'Run tests', 'command': 'pytest -q'},
            {'name': 'Empty', 'command': ''},
          ],
        });
      }
      if (request.url.path == '/api/workbench/terminal' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        actions.add('${body['action']}');
        if (body['action'] == 'start') {
          return jsonResponse({
            'id': 't1',
            'cwd': '/w',
            'owner': 's1',
            'output': 'hello',
            'cursor': 5,
          });
        }
        return jsonResponse({});
      }
      if (request.url.path == '/api/workbench/terminals') {
        polls++;
        if (polls == 1) {
          return jsonResponse({
            'items': [
              {'id': 't1', 'cwd': '/w', 'owner': 's1', 'output': 'world', 'cursor': 10},
            ],
          });
        }
        if (polls == 2) {
          return jsonResponse({
            'items': [
              {'id': 't1', 'cwd': '/w', 'owner': 's1', 'output': 'again', 'cursor': 15, 'reset': true},
            ],
          });
        }
        return jsonResponse({
          'items': [
            {'id': 't1', 'cwd': '/w', 'owner': 's1', 'cursor': 15, 'exit': 0},
          ],
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    addTearDown(chat.dispose);
    await tester.pumpWidget(wrap(Scaffold(body: TerminalPanel(chat: chat))));
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Run project script'), findsOneWidget);

    await tester.tap(find.byTooltip('Run project script'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Run tests'));
    await tester.pump();

    await tester.tap(find.text('Esc'));
    await tester.tap(find.text('Tab'));
    await tester.tap(find.text('Ctrl-C'));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_left_rounded));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_right_rounded));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(actions.contains('input'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(actions.contains('close'), isTrue);
  });

  testWidgets('terminal panel shows its startup error state', (tester) async {
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/terminal') {
        return jsonResponse({'error': 'terminal unavailable'}, status: 500);
      }
      return jsonResponse({'items': []});
    });
    final chat = ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    addTearDown(chat.dispose);
    await tester.pumpWidget(wrap(Scaffold(body: TerminalPanel(chat: chat))));
    await tester.pumpAndSettle();
    expect(find.text('No terminal'), findsOneWidget);
  });
}
