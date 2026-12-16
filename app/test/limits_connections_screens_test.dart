import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/settings/connections_screen.dart';
import 'package:freehand_app/ui/settings/limits_screen.dart';

import 'support/screen_test_helpers.dart';

Future<void> pumpScreen(WidgetTester tester, AppState app, Widget screen) async {
  await tester.pumpWidget(screenApp(app, screen));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('limits screen renders provider windows and checks OpenCode Go', (tester) async {
    useLargeScreen(tester);
    final future = DateTime.now().add(const Duration(hours: 2)).millisecondsSinceEpoch;
    final old = DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/limits') {
        return jsonResponse({
          'items': [
            {
              'id': 'chatgpt',
              'name': 'ChatGPT',
              'plan': 'Plus',
              'source': 'Codex CLI',
              'state': 'ok',
              'manage': 'https://chatgpt.com/account',
              'windows': [
                {'id': 'primary', 'used_percent': 42, 'minutes': 300, 'resets_at': future / 1000},
                {'id': 'secondary', 'used_percent': 95, 'minutes': 10080, 'resets_at': old / 1000},
              ],
            },
            {'id': 'missing', 'name': 'Missing', 'state': 'missing', 'install': 'npm i -g codex'},
            {'id': 'signed', 'name': 'Signed out', 'state': 'signed_out'},
            {'id': 'error', 'name': 'Broken', 'state': 'error', 'detail': 'HTTP 500', 'manage': 'https://example.com'},
          ],
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const LimitsScreen());
    expect(find.text('ChatGPT'), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
    expect(find.text('Primary window · 5h 0m'), findsOneWidget);
    expect(find.text('Secondary window · 168h 0m'), findsOneWidget);
    expect(find.textContaining('not installed on this phone'), findsOneWidget);
    expect(find.textContaining('Sign in to Codex'), findsOneWidget);
    expect(find.text('HTTP 500'), findsOneWidget);
    expect(find.text('npm i -g codex'), findsOneWidget);

    await tester.tap(find.text('Manage plan').first);
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'sk-test');
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.textContaining('HTTP 400'), findsOneWidget);
  });

  testWidgets('limits screen shows empty and error states', (tester) async {
    final empty = connectedApp(
      httpClient: apiMock((request) async => jsonResponse({'items': []})),
    );
    addTearDown(empty.dispose);
    await pumpScreen(tester, empty, const LimitsScreen());
    expect(find.textContaining('Codex CLI'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    final failing = AppState();
    addTearDown(failing.dispose);
    await pumpScreen(tester, failing, const LimitsScreen());
    expect(find.text('Could not check limits'), findsOneWidget);
  });

  testWidgets('connections screen lists, tests, switches and removes connections', (tester) async {
    final actions = <Map<String, dynamic>>[];
    var testFails = false;
    final presets = [
      {
        'name': 'OpenAI preset',
        'config': {
          'provider': 'openai-chat',
          'api_base': 'https://api.example.com/v1',
          'model': 'gpt-6',
          'auth': 'api_key',
        },
      },
      {
        'name': 'Provider only',
        'config': {'provider': 'anthropic', 'auth': 'oauth'},
      },
    ];
    final items = [
      {
        'id': 'c1',
        'name': 'Main',
        'config': {'model': 'gpt-6', 'api_base': 'https://api.example.com/v1', 'auth': 'api_key'},
        'credential': {'ready': true},
      },
      {
        'id': 'c2',
        'name': 'Fallback',
        'default_model': 'gpt-5',
        'config': {
          'provider': 'openai-chat',
          'api_base': 'https://opencode.ai/inference/go/openai/v1',
          'auth': 'api_key',
        },
        'credential': {'ready': false},
      },
    ];
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse({'items': items, 'presets': presets, 'active': 'c1'});
        case '/api/workbench/connection':
          actions.add(jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse({});
        case '/api/workbench/connection-models':
          if (testFails) return jsonResponse({'error': '403'}, status: 403);
          return jsonResponse({'models': ['gpt-6', 'gpt-5']});
        case '/api/models':
          if (testFails) return jsonResponse({'error': '403'}, status: 403);
          return jsonResponse(modelsReplyJson(models: [
            {'id': 'gpt-6', 'label': 'GPT-6'},
            {'id': 'gpt-5', 'label': 'GPT-5'},
          ]));
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const ConnectionsScreen());
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Fallback'), findsOneWidget);
    expect(find.textContaining('key missing'), findsOneWidget);

    await tester.tap(find.byTooltip('Test connection').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Connected: 2 models'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    testFails = true;
    await tester.tap(find.byTooltip('Test connection').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('OpenCode Go returned 403'), findsOneWidget);
    testFails = false;

    await tester.tap(find.byTooltip('Use for new conversations'));
    await tester.pumpAndSettle();
    expect(actions.last['operation'], 'activate');

    await tester.tap(find.text('Main'));
    await tester.pumpAndSettle();
    expect(find.text('Edit connection'), findsOneWidget);
    await tester.tap(find.byType(TextField).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Choose a model'), findsOneWidget);
    await tester.tap(find.text('gpt-5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and use'));
    await tester.pumpAndSettle();
    expect(actions.last['operation'], 'save');

    await tester.tap(find.byTooltip('Update models').first);
    await tester.pumpAndSettle();
    final updated = actions.lastWhere((a) => a['operation'] == 'models');
    expect(updated['id'], 'c1');
    expect(updated['models'], ['gpt-6', 'gpt-5']);

    await tester.tap(find.byTooltip('Add a connection'));
    await tester.pumpAndSettle();
    expect(find.text('Add a connection'), findsOneWidget);
    expect(find.text('Provider only'), findsOneWidget);
    await tester.tap(find.text('OpenAI preset'));
    await tester.pumpAndSettle();
    expect(find.text('New connection'), findsOneWidget);
    await tester.tap(find.text('Save and use'));
    await tester.pumpAndSettle();
    expect(actions.last['operation'], 'save');

    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove connection?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(actions.last['operation'], 'delete');
  });

  testWidgets('connections screen falls back to OpenCode Go built-in models on provider errors', (tester) async {
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/connections') {
        return jsonResponse({
          'items': [
            {
              'id': 'go',
              'name': 'Go',
              'config': {
                'provider': 'openai-chat',
                'api_base': 'https://opencode.ai/inference/go/openai/v1',
                'auth': 'api_key',
              },
              'credential': {'ready': true},
            },
          ],
          'presets': [],
          'active': 'go',
        });
      }
      if (request.url.path == '/api/models') {
        return jsonResponse({'error': 'unauthorized'}, status: 401);
      }
      if (request.url.path == '/api/workbench/connection-models') {
        return jsonResponse({'error': 'unauthorized'}, status: 401);
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const ConnectionsScreen());
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Choose a model'), findsOneWidget);
    expect(find.text('GPT-5'), findsNothing);
    expect(find.text('Kimi K3'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('connections screen shows its error state without a client', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await pumpScreen(tester, app, const ConnectionsScreen());
    expect(find.text('Could not load connections'), findsOneWidget);
  });
}
