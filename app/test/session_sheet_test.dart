import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/chat/session_sheet.dart';
import 'package:http/http.dart' as http;

import 'support/screen_test_helpers.dart';

AppState _app(http.Client client) => connectedApp(httpClient: client);

Future<void> openSessionSheet(WidgetTester tester, AppState app, ChatController chat, {void Function(String, List<String>)? onRewind}) async {
  await tester.pumpWidget(screenApp(
    app,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showSessionSheet(context, app: app, chat: chat, onRewindDraft: onRewind),
            child: const Text('open session'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open session'));
  await tester.pumpAndSettle();
}

Map<String, Object?> _stateJson({int? since}) => {
      'id': 's1',
      'title': 'Chat',
      'cwd': '/w',
      'project': 'projects',
      'context_tokens': 1234,
      'context_window': 8000,
      'cost': r'$0.01',
      'model': 'gpt-6',
      'model_calls': 2,
      'commands': 3,
      if (since != null) 'since': since,
    };

Map<String, Object?> _sessionDetail({List<Object?> history = const []}) => {
      'state': _stateJson(),
      'history': history,
    };

void main() {
  testWidgets('session sheet shows facts and handles rename, pin, branch, context and undo', (tester) async {
    useLargeScreen(tester);
    final requests = <http.Request>[];
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/sessions/s1':
          return jsonResponse(_sessionDetail());
        case '/api/sessions/s1/title':
        case '/api/sessions/s1/flag':
        case '/api/sessions/s1/undo':
          return jsonResponse(request.url.path.endsWith('/undo') ? {'files': ['a.txt', 'b.txt']} : {});
        case '/api/sessions/s1/branch':
          return jsonResponse({'id': 'b1'});
        case '/api/sessions/s1/context':
          return jsonResponse({'text': 'Model context text'});
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson());
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = _app(client);
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's1', title: 'Chat', project: 'projects'),
    );
    chat.state = SessionState.fromJson(_stateJson(since: 1765000000));
    addTearDown(chat.dispose);

    await openSessionSheet(tester, app, chat);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.textContaining('projects'), findsOneWidget);
    expect(find.text('context'), findsOneWidget);
    expect(find.text(r'$0.01'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Rename conversation'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Renamed');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('open session'), findsOneWidget);
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/title'), isTrue);

    await tester.tap(find.text('open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin conversation'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/flag'), isTrue);

    await tester.tap(find.text('open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Branch from here'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/branch'), isTrue);
    expect(find.text('Branched into b1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("View the model's context"));
    await tester.pumpAndSettle();
    expect(find.text('Model context text'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo the last turn'));
    await tester.pumpAndSettle();
    expect(find.text('2 file(s) restored'), findsOneWidget);
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/undo'), isTrue);
  });

  testWidgets('session sheet copies, shares, archives and deletes a conversation', (tester) async {
    useLargeScreen(tester);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final requests = <http.Request>[];
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/sessions/s1/export':
          return http.Response(request.url.queryParameters['format'] == 'html' ? '<h1>Chat</h1>' : '# Chat', 200);
        case '/api/sessions/s1/delete':
          return jsonResponse({});
        case '/api/sessions/s1/flag':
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
    final app = _app(client);
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's1', title: 'Chat', project: 'projects'),
    );
    addTearDown(chat.dispose);

    await openSessionSheet(tester, app, chat);
    await tester.tap(find.text('Copy as Markdown'));
    await tester.pumpAndSettle();
    expect(find.text('Conversation copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/flag'), isTrue);

    await tester.tap(find.text('open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/delete'), isTrue);
  });

  testWidgets('session sheet rewind asks for confirmation and returns the draft', (tester) async {
    useLargeScreen(tester);
    final requests = <http.Request>[];
    final client = apiMock((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/sessions/s1':
          return jsonResponse(_sessionDetail());
        case '/api/sessions/s1/rewind-preview':
          return jsonResponse({'files': [], 'off': ''});
        case '/api/sessions/s1/rewind':
          return jsonResponse({
            'files': 0,
            'conversation': true,
            'overwritten': [],
            'text': 'restored text',
            'pictures': ['a.png'],
          });
        case '/api/state':
          return jsonResponse(overviewJson());
        case '/api/settings':
          return jsonResponse(settingsJson());
        case '/api/models':
          return jsonResponse(modelsReplyJson());
      }
      return jsonResponse({'error': 'not found'}, status: 404);
    });
    final app = _app(client);
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's1', title: 'Chat', project: 'projects'),
    );
    chat.state = SessionState.fromJson(_stateJson());
    chat.timeline.reset(
      history: [
        TimelineEvent('user', {'text': 'first message', 'n': 0}),
        TimelineEvent('user', {'text': 'second message', 'n': 1}),
      ],
      state: chat.state,
    );
    addTearDown(chat.dispose);
    String? restoredText;
    List<String>? restoredPictures;
    await openSessionSheet(
      tester,
      app,
      chat,
      onRewind: (text, pictures) {
        restoredText = text;
        restoredPictures = pictures;
      },
    );
    await tester.tap(find.text('Rewind to a message'));
    await tester.pumpAndSettle();
    expect(find.text('Rewind to'), findsOneWidget);
    await tester.tap(find.text('second message'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Undo'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path == '/api/sessions/s1/rewind'), isTrue);
    expect(restoredText, 'restored text');
    expect(restoredPictures, ['a.png']);
    expect(find.text('Conversation rewound'), findsOneWidget);
  });

  testWidgets('session sheet rewind reports when there is nothing to rewind', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async => jsonResponse(overviewJson()));
    final app = _app(client);
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's1', title: 'Chat', project: 'projects'),
    );
    addTearDown(chat.dispose);
    await openSessionSheet(tester, app, chat);
    await tester.tap(find.text('Rewind to a message'));
    await tester.pump();
    expect(find.text('There is nothing to rewind yet'), findsOneWidget);
  });

  testWidgets('session sheet shows pinned state for a pinned conversation', (tester) async {
    useLargeScreen(tester);
    final client = apiMock((request) async => jsonResponse(overviewJson()));
    final app = _app(client);
    addTearDown(app.dispose);
    final chat = ChatController(
      api: app.client!,
      session: const SessionRow(id: 's1', title: 'Pinned', project: 'projects', pinned: true),
    );
    addTearDown(chat.dispose);
    await openSessionSheet(tester, app, chat);
    expect(find.text('Unpin conversation'), findsOneWidget);
  });
}
