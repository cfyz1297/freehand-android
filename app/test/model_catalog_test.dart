import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/chat/model_catalog.dart';
import 'package:freehand_app/ui/settings/connections_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_test_helpers.dart';

Future<void> openCatalog(WidgetTester tester, AppState app, void Function(ModelChoice?) onResult) async {
  await tester.pumpWidget(screenApp(
    app,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              onResult(await showModelCatalog(
                context,
                app: app,
                connection: 'c1',
                model: 'gpt-6',
                effort: 'low',
              ));
            },
            child: const Text('open catalog'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open catalog'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'model_favorites_c1': ['gpt-6'],
      'model_recent_c1': ['gpt-5'],
    });
  });

  testWidgets('model catalog shows channels, warnings, favorites and returns a choice', (tester) async {
    useLargeScreen(tester);
    final connections = {
      'items': [
        {
          'id': 'c1',
          'name': 'Main',
          'config': {'api_base': 'https://api.example.com/v1', 'model': 'gpt-6'},
        },
        {
          'id': 'c2',
          'name': 'Go',
          'config': {'api_base': 'https://opencode.ai/inference/go/openai/v1', 'model': 'kimi-k3'},
        },
        {
          'id': 'c3',
          'name': 'Empty',
          'config': {'api_base': 'https://empty.example.com/v1', 'model': ''},
        },
      ],
      'active': 'c1',
    };
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/connections') return jsonResponse(connections);
      if (request.url.path == '/api/models') {
        switch (request.url.queryParameters['connection']) {
          case 'c1':
            return jsonResponse({
              'models': [
                {'id': 'gpt-6', 'label': 'GPT-6', 'description': 'Fast model'},
                {'id': 'gpt-5', 'label': 'GPT-5'},
              ],
              'current': 'gpt-6',
              'models_scope': '',
              'efforts': {
                'gpt-6': ['low', 'high'],
                'gpt-5': ['low'],
              },
            });
          case 'c2':
            return jsonResponse({'error': 'no permission'}, status: 403);
          default:
            return jsonResponse({'models': [], 'current': '', 'models_scope': '', 'efforts': {}});
        }
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    ModelChoice? result;
    await openCatalog(tester, app, (value) => result = value);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);
    expect(find.text('Empty'), findsOneWidget);
    expect(find.text('GPT-6'), findsOneWidget);
    expect(find.text('GPT-5'), findsOneWidget);
    expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.star_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.star_border_rounded), findsNothing);

    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(find.textContaining('built-in OpenCode Go list is shown'), findsOneWidget);
    expect(find.text('Kimi K3'), findsOneWidget);

    await tester.tap(find.text('Empty'));
    await tester.pump();
    expect(find.textContaining('No models returned'), findsOneWidget);

    await tester.tap(find.text('Main'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'gpt-5');
    await tester.pump();
    expect(find.text('GPT-6'), findsNothing);
    await tester.tap(find.text('GPT-5'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.connection, 'c1');
    expect(result!.model, 'gpt-5');
    expect(result!.effort, 'low');
  });

  testWidgets('model catalog picks reasoning effort and opens connection management', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/connections') {
        return jsonResponse({
          'items': [
            {
              'id': 'c1',
              'name': 'Main',
              'config': {'api_base': 'https://api.example.com/v1', 'model': 'gpt-6'},
            },
          ],
          'active': 'c1',
        });
      }
      if (request.url.path == '/api/models') {
        return jsonResponse({
          'models': [
            {'id': 'gpt-6', 'label': 'GPT-6'},
          ],
          'current': 'gpt-6',
          'models_scope': '',
          'efforts': {
            'gpt-6': ['low', 'high'],
          },
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    ModelChoice? result;
    await openCatalog(tester, app, (value) => result = value);
    await tester.tap(find.text('high'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.model, 'gpt-6');
    expect(result!.effort, 'high');

    await tester.tap(find.text('open catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage connections'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionsScreen), findsOneWidget);
  });

  testWidgets('model catalog reports a missing connection', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await openCatalog(tester, app, (_) {});
    expect(find.text('Not connected'), findsOneWidget);
  });

  testWidgets('model catalog renders model IDs returned as strings', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      if (request.url.path == '/api/workbench/connections') {
        return jsonResponse({
          'items': [
            {
              'id': 'c1',
              'name': 'Main',
              'config': {'api_base': 'https://api.example.com/v1', 'model': 'kimi-k3'},
            },
          ],
          'active': 'c1',
        });
      }
      if (request.url.path == '/api/models') {
        return jsonResponse({
          'models': ['deepseek-v4.1-flash', 'kimi-k3'],
          'current': 'kimi-k3',
          'models_scope': '',
          'efforts': {
            'kimi-k3': ['low', 'high'],
          },
        });
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client);
    addTearDown(app.dispose);
    ModelChoice? result;
    await openCatalog(tester, app, (value) => result = value);
    expect(find.text('deepseek-v4.1-flash'), findsOneWidget);
    expect(find.text('kimi-k3'), findsOneWidget);
    await tester.tap(find.text('deepseek-v4.1-flash'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.model, 'deepseek-v4.1-flash');
    expect(result!.label, 'deepseek-v4.1-flash');
  });
}
