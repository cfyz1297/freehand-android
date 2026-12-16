import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/chat/provider_sheet.dart';
import 'package:freehand_app/ui/settings/connections_screen.dart';
import 'package:http/http.dart' as http;

import 'support/screen_test_helpers.dart';

Future<void> openProviderSheet(WidgetTester tester, AppState app) async {
  await tester.pumpWidget(screenApp(
    app,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showProviderSheet(context, app),
            child: const Text('open providers'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open providers'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('provider sheet activates credentials, adds a key and selects a connection model', (tester) async {
    useLargeScreen(tester);
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => false);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final requests = <http.Request>[];
    final credentials = [
      {'id': 'openai', 'label': 'OpenAI API key', 'present': true, 'detail': 'sk-…'},
      {'id': 'chatgpt', 'label': 'ChatGPT', 'present': false},
      {'id': 'custom', 'label': 'New key', 'present': false},
    ];
    final connections = {
      'items': [
        {
          'id': 'c1',
          'name': 'My gateway',
          'config': {'model': 'gpt-6', 'api_base': 'https://api.example.com/v1'},
          'credential': {'ready': true},
        },
        {
          'id': 'current',
          'name': 'Current',
          'config': {'model': 'x'},
        },
      ],
      'active': 'c1',
    };
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse(connections);
        case '/api/provider':
          return jsonResponse({});
        case '/api/login':
          final body = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Map<String, dynamic>;
          if (body.containsKey('key')) return jsonResponse({'result': 'ok'});
          return jsonResponse({
            'signin': {'url': 'https://example.com/signin'},
          });
        case '/api/workbench/connection-models':
          return jsonResponse({
            'models': ['gpt-6', 'gpt-5'],
          });
        case '/api/workbench/connection':
          return jsonResponse({});
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson(credentials: credentials));
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client, settings: settingsJson(credentials: credentials));
    addTearDown(app.dispose);
    await openProviderSheet(tester, app);
    expect(find.text('Models & keys'), findsOneWidget);
    expect(find.text('OpenAI API key'), findsOneWidget);
    expect(find.textContaining('Connected · sk-'), findsOneWidget);
    expect(find.text('My gateway'), findsOneWidget);
    expect(find.textContaining('active'), findsOneWidget);

    await tester.tap(find.text('OpenAI API key'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/provider'), isTrue);

    await tester.tap(find.text('ChatGPT'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sign-in'), findsOneWidget);

    await tester.tap(find.text('New key'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sk-test');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(requests.where((r) => r.url.path == '/api/login').any((r) => r.body.contains('sk-test')), isTrue);

    await tester.tap(find.text('My gateway'));
    await tester.pumpAndSettle();
    expect(
      requests.where((r) => r.url.path == '/api/workbench/connection').any((r) => r.body.contains('activate')),
      isTrue,
    );

    await tester.tap(find.text('Model'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Choose a model'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'gpt-5');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'gpt-5').first);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      requests.where((r) => r.url.path == '/api/workbench/connection').any((r) => r.body.contains('"model":"gpt-5"')),
      isTrue,
    );

    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/state'), isTrue);
  });

  testWidgets('custom connection dialog loads fallback models, picks one and saves', (tester) async {
    useLargeScreen(tester);
    final actions = <Map<String, dynamic>>[];
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse({'items': [], 'active': ''});
        case '/api/workbench/connection':
          actions.add(jsonDecode(request.body) as Map<String, dynamic>);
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
    await openProviderSheet(tester, app);
    await tester.tap(find.text('OpenCode / custom key'));
    await tester.pumpAndSettle();
    expect(find.text('OpenCode / custom key'), findsWidgets);

    await tester.tap(find.text('Load models'));
    await tester.pumpAndSettle();
    expect(find.textContaining('models loaded'), findsOneWidget);

    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a model'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Qwen4');
    await tester.pump();
    expect(find.text('Qwen4 Max'), findsOneWidget);
    await tester.tap(find.text('Qwen4 Max'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save and use'));
    await tester.pumpAndSettle();
    expect(actions, isNotEmpty);
    expect(actions.last['config']['model'], 'qwen4-max');
  });

  testWidgets('custom connection dialog validates API base, model loading and required fields', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async {
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse({'items': [], 'active': ''});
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
    await openProviderSheet(tester, app);
    await tester.tap(find.text('OpenCode / custom key'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '');
    await tester.tap(find.text('Load models'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the API base URL first.'), findsOneWidget);

    await tester.enterText(fields.at(1), 'http://example.com/v1');
    await tester.tap(find.text('Load models'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use https:// for a remote API'), findsOneWidget);
    await tester.tap(find.text('Save and use'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use https:// for a remote API'), findsOneWidget);

    await tester.enterText(fields.at(1), 'https://opencode.ai/inference/openai/v1');
    await tester.tap(find.text('Load models'));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), 'https://example.com/v1');
    await tester.tap(find.text('Load models'));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(0), '');
    await tester.tap(find.text('Save and use'));
    await tester.pumpAndSettle();
    expect(find.text('Name, API base and model are required.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('provider sheet changes and removes an API key and opens connections', (tester) async {
    useLargeScreen(tester);
    final requests = <http.Request>[];
    final credentials = [
      {'id': 'openai', 'label': 'OpenAI API key', 'present': true, 'source': 'saved', 'detail': 'OPENAI_API_KEY'},
      {'id': 'vertex', 'label': 'Google Vertex AI', 'present': true, 'source': 'sign-in', 'detail': 'Google Cloud sign-in'},
    ];
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse({'items': [], 'active': ''});
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson(credentials: credentials));
        case '/api/models':
          return jsonResponse(modelsReplyJson());
        case '/api/provider':
        case '/api/logout':
        case '/api/workbench/connection':
          return jsonResponse({});
        case '/api/login':
          return jsonResponse({'result': 'ok'});
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client, settings: settingsJson(credentials: credentials));
    addTearDown(app.dispose);
    await openProviderSheet(tester, app);
    expect(find.byTooltip('API key actions'), findsOneWidget);
    await tester.tap(find.byTooltip('API key actions'));
    await tester.pumpAndSettle();
    expect(find.text('Change key'), findsOneWidget);
    expect(find.text('Remove key'), findsOneWidget);
    await tester.tap(find.text('Change key'));
    await tester.pumpAndSettle();
    expect(find.text('Change OpenAI API key'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'sk-new');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      requests.where((r) => r.url.path == '/api/login').any((r) => r.body.contains('sk-new')),
      isTrue,
    );

    await tester.tap(find.byTooltip('API key actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove key'));
    await tester.pumpAndSettle();
    expect(find.text('Remove API key?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(
      requests.where((r) => r.url.path == '/api/logout').any((r) => r.body.contains('"service":"openai"')),
      isTrue,
    );

    await tester.tap(find.text('Manage connections'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionsScreen), findsOneWidget);
  });

  testWidgets('provider sheet removes all API keys and per-connection keys', (tester) async {
    useLargeScreen(tester);
    final requests = <http.Request>[];
    final credentials = [
      {'id': 'openai', 'label': 'OpenAI API key', 'present': true, 'source': 'saved', 'detail': 'OPENAI_API_KEY'},
      {'id': 'chatgpt', 'label': 'ChatGPT', 'present': true, 'source': 'sign-in', 'detail': 'me@example.com'},
      {'id': 'vertex', 'label': 'Google Vertex AI', 'present': true, 'source': 'sign-in', 'detail': 'Google Cloud sign-in'},
    ];
    final connections = {
      'items': [
        {
          'id': 'c1',
          'name': 'Gateway',
          'config': {'provider': 'openai-chat', 'api_base': 'https://api.example.com/v1', 'model': 'gpt-6'},
          'credential': {'ready': true, 'saved': true},
        },
      ],
      'active': 'c1',
    };
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/workbench/connections':
          return jsonResponse(connections);
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson(credentials: credentials));
        case '/api/models':
          return jsonResponse(modelsReplyJson());
        case '/api/logout':
        case '/api/workbench/connection':
          return jsonResponse({});
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = connectedApp(httpClient: client, settings: settingsJson(credentials: credentials));
    addTearDown(app.dispose);
    await openProviderSheet(tester, app);
    await tester.tap(find.text('Remove all API keys'));
    await tester.pumpAndSettle();
    expect(find.text('Remove all API keys?'), findsOneWidget);
    await tester.tap(find.text('Remove all'));
    await tester.pumpAndSettle();
    final logouts = requests.where((r) => r.url.path == '/api/logout').map((r) => r.body).toList();
    expect(logouts.any((body) => body.contains('"service":"openai"')), isTrue);
    expect(logouts.any((body) => body.contains('"service":"chatgpt"')), isTrue);
    expect(logouts.any((body) => body.contains('"service":"vertex"')), isFalse);
    expect(
      requests
          .where((r) => r.url.path == '/api/workbench/connection')
          .any((r) => r.body.contains('"remove_key":true') && r.body.contains('"id":"c1"')),
      isTrue,
    );
  });
}
