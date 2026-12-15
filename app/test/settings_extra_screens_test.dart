import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/sessions/search_screen.dart';
import 'package:freehand_app/ui/settings/all_features_screen.dart';
import 'package:freehand_app/ui/settings/limits_screen.dart';
import 'package:freehand_app/ui/settings/mcp_screen.dart';
import 'package:freehand_app/ui/settings/skills_screen.dart';
import 'package:http/http.dart' as http;

import 'support/screen_test_helpers.dart';

class _ActiveApp extends AppState {
  ChatController? active;

  @override
  ChatController? get activeChat => active;
}

Future<void> pumpScreen(WidgetTester tester, AppState app, Widget screen) async {
  await tester.pumpWidget(screenApp(app, screen));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('search screen debounces queries and returns projects and sessions', (tester) async {
    final client = apiMock((request) async {
      if (request.url.path == '/api/search') {
        return jsonResponse({
          'hits': [
            {...sessionJson(id: 's1', title: 'Found chat'), 'line': 'a matching line'},
          ],
          'projects': [
            {'path': '/p', 'name': 'Project One', 'sessions': [], 'count': 2},
          ],
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    Object? result;
    await tester.pumpWidget(screenApp(
      app,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                result = await Navigator.of(context).push<Object?>(
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                );
              },
              child: const Text('open search'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open search'));
    await tester.pumpAndSettle();
    expect(find.text('Search everything'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump();
    expect(find.text('Project One'), findsOneWidget);
    expect(find.text('Found chat'), findsOneWidget);

    await tester.tap(find.text('Project One'));
    await tester.pumpAndSettle();
    expect(result, isA<ProjectGroup>());

    await tester.tap(find.text('open search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Found chat'));
    await tester.pumpAndSettle();
    expect(result, isA<SessionRow>());
    expect((result! as SessionRow).id, 's1');
  });

  testWidgets('search screen handles failed requests and clearing the query', (tester) async {
    final client = apiMock((request) async => jsonResponse({'error': 'search down'}, status: 500));
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const SearchScreen());
    await tester.enterText(find.byType(TextField), 'bad');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump();
    expect(find.text('Search failed'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Search everything'), findsOneWidget);
  });

  testWidgets('search screen ignores a slow older response after a newer query', (tester) async {
    final first = Completer<http.Response>();
    final second = Completer<http.Response>();
    final firstStarted = Completer<void>();
    final secondStarted = Completer<void>();
    final client = apiMock((request) async {
      final q = request.url.queryParameters['q'];
      if (q == 'first') {
        if (!firstStarted.isCompleted) firstStarted.complete();
        return first.future;
      }
      if (q == 'second') {
        if (!secondStarted.isCompleted) secondStarted.complete();
        return second.future;
      }
      return jsonResponse({'hits': [], 'projects': []});
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const SearchScreen());
    await tester.enterText(find.byType(TextField), 'first');
    await tester.pump(const Duration(milliseconds: 300));
    await firstStarted.future;
    await tester.enterText(find.byType(TextField), 'second');
    await tester.pump(const Duration(milliseconds: 300));
    await secondStarted.future;

    second.complete(jsonResponse({
      'hits': [sessionJson(id: 's2', title: 'Second result')],
      'projects': [],
    }));
    await tester.pump();
    await tester.pump();
    expect(find.text('Second result'), findsOneWidget);

    first.complete(jsonResponse({
      'hits': [sessionJson(id: 's1', title: 'First result')],
      'projects': [],
    }));
    await tester.pump();
    await tester.pump();
    expect(find.text('Second result'), findsOneWidget);
    expect(find.text('First result'), findsNothing);
  });

  testWidgets('all features hub navigates to a management screen', (tester) async {
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/limits') return jsonResponse({'items': []});
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const AllFeaturesScreen());
    expect(find.text('Connections'), findsOneWidget);
    expect(find.text('Skills'), findsOneWidget);
    await tester.tap(find.text('Plan limits'));
    await tester.pumpAndSettle();
    expect(find.byType(LimitsScreen), findsOneWidget);
  });

  testWidgets('all features hub shows the current conversation workbench card', (tester) async {
    final app = _ActiveApp();
    final api = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: apiMock((request) async => jsonResponse({})),
    );
    final chat = ChatController(
      api: api,
      session: const SessionRow(id: 's1', title: 'Chat', project: 'workspace'),
    );
    app.active = chat;
    addTearDown(chat.dispose);
    addTearDown(app.dispose);
    await tester.pumpWidget(screenApp(app, const AllFeaturesScreen()));
    expect(find.text('Current conversation'), findsOneWidget);
    expect(find.text('Workbench'), findsOneWidget);
  });

  testWidgets('MCP screen opens tools, adds and removes servers', (tester) async {
    final mcpCalls = <Map<String, dynamic>>[];
    var toolMode = 'tools';
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/mcp/files/tools':
          if (toolMode == 'empty') return jsonResponse({'tools': []});
          if (toolMode == 'error') return jsonResponse({'error': 'server unreachable'}, status: 500);
          return jsonResponse({
            'tools': [
              {'name': 'read_file', 'description': 'Reads a file'},
            ],
          });
        case '/api/mcp':
          mcpCalls.add(request.body.isEmpty ? {} : jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse({});
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson(mcp: [
            {'name': 'files', 'target': 'npx filesystem'},
          ]));
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(
      httpClient: client,
      settings: settingsJson(mcp: [
        {'name': 'files', 'target': 'npx filesystem'},
      ]),
    );
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const McpScreen());
    expect(find.text('files'), findsOneWidget);
    expect(find.text('npx filesystem'), findsOneWidget);

    await tester.tap(find.text('files'));
    await tester.pumpAndSettle();
    expect(find.text('files tools'), findsOneWidget);
    expect(find.text('read_file'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    toolMode = 'empty';
    await tester.tap(find.text('files'));
    await tester.pumpAndSettle();
    expect(find.text('No tools'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    toolMode = 'error';
    await tester.tap(find.text('files'));
    await tester.pumpAndSettle();
    expect(find.text('Could not reach this server'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add a server'));
    await tester.pumpAndSettle();
    expect(find.text('Add an MCP server'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'myserver');
    await tester.enterText(find.byType(TextField).at(1), 'node server.js');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(mcpCalls, isNotEmpty);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Remove files?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(mcpCalls.length, greaterThanOrEqualTo(2));
  });

  testWidgets('MCP screen shows its empty state', (tester) async {
    final app = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({})),
      settings: settingsJson(),
    );
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const McpScreen());
    expect(find.text('No MCP servers'), findsOneWidget);
  });

  testWidgets('skills screen lists, edits, adds and removes skills', (tester) async {
    final items = <Map<String, Object?>>[
      {
        'name': 'release',
        'text': '---\ndescription: "Release checklist"\n---\n\nSteps',
        'path': '~/.freehand/skills/release',
      },
      {
        'name': 'plain',
        'text': '# Header\nBody line',
        'path': '~/.freehand/skills/plain',
      },
    ];
    final actions = <String>[];
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/skills':
          return jsonResponse({'items': items});
        case '/api/workbench/skill':
          actions.add(request.body);
          if (request.body.contains('remove')) items.removeWhere((item) => item['name'] == 'release');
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
    await pumpScreen(tester, app, const SkillsScreen());
    expect(find.text('release'), findsOneWidget);
    expect(find.text('Release checklist'), findsOneWidget);
    expect(find.text('plain'), findsOneWidget);
    expect(find.text('Header'), findsOneWidget);

    await tester.tap(find.text('release'));
    await tester.pumpAndSettle();
    expect(find.text('Edit skill'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('New skill'));
    await tester.pumpAndSettle();
    expect(find.text('New skill'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'newskill');
    await tester.enterText(find.byType(TextField).at(1), 'New instructions');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(actions, isNotEmpty);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Remove release?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('plain'), findsOneWidget);
  });

  testWidgets('skills screen shows empty and error states', (tester) async {
    final empty = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'items': []})),
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, empty, const SkillsScreen());
    expect(find.text('No skills yet'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    final failing = AppState();
    addTearDown(failing.dispose);
    await pumpScreen(tester, failing, const SkillsScreen());
    expect(find.text('Could not load skills'), findsOneWidget);
  });
}
