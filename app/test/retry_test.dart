import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/chat/message_view.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('failed turn shows Try again and invokes the retry', (tester) async {
    var retried = 0;
    final note = NoteEntry(1, kind: 'turn_end', data: {'status': 'error', 'summary': 'provider failed'});
    await tester.pumpWidget(wrap(ActivityBlock(entries: [note], onRetry: () => retried++)));
    expect(find.text('Error: provider failed'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(retried, 1);
  });

  testWidgets('chat feed labels follow the Russian locale', (tester) async {
    final note = NoteEntry(1, kind: 'turn_end', data: {'status': 'error', 'summary': 'сбой'});
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      home: Scaffold(body: ActivityBlock(entries: [note], onRetry: () {})),
    ));
    expect(find.text('Ошибка: сбой'), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
  });

  test('retryLast rewinds to before the last message and resends its pictures', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/rewind')) {
          return http.Response(jsonEncode({'files': 0, 'conversation': true, 'overwritten': []}), 200);
        }
        if (request.url.path.endsWith('/message')) {
          return http.Response(jsonEncode({'result': 'ok'}), 200);
        }
        return http.Response(jsonEncode({
          'state': {'id': 's', 'cwd': '/w', 'title': 'T'},
          'history': [],
        }), 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'retry me', 'n': 0, 'pictures': ['a.png']}));
    chat.timeline.state = const SessionState(id: 's', title: 'T', cwd: '/w');
    await chat.retryLast();

    final rewind = requests.first;
    expect(rewind.url.path, '/api/sessions/s/rewind');
    expect(jsonDecode(rewind.body), {'n': 0, 'what': 'conversation', 'force': false});
    final message = requests.last;
    expect(message.url.path, '/api/sessions/s/message');
    final body = jsonDecode(message.body) as Map<String, dynamic>;
    expect(body['text'], 'retry me');
    expect(body['mode'], 'steer');
    expect(body['pictures'], ['a.png']);
  });

  test('editLast rewinds to the edited message itself, including message 0', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/rewind')) {
          return http.Response(jsonEncode({'files': 0, 'conversation': true, 'overwritten': []}), 200);
        }
        return http.Response(jsonEncode({
          'state': {'id': 's', 'cwd': '/w', 'title': 'T'},
          'history': [],
        }), 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'first', 'n': 0}));
    chat.timeline.state = const SessionState(id: 's', title: 'T', cwd: '/w');
    expect(await chat.editLast(), 'first');
    final rewind = requests.firstWhere((r) => r.url.path.endsWith('/rewind'));
    expect(jsonDecode(rewind.body), {'n': 0, 'what': 'conversation', 'force': false});
  });

  test('failed retry returns the removed message and pictures for draft recovery', () async {
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rewind')) {
          return http.Response(jsonEncode({'files': 0, 'conversation': true, 'overwritten': []}), 200);
        }
        if (request.url.path.endsWith('/message')) {
          return http.Response('{"error":"provider down"}', 500);
        }
        return http.Response(jsonEncode({
          'state': {'id': 's', 'cwd': '/w', 'title': 'T'},
          'history': [],
        }), 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'retry me', 'n': 0, 'pictures': ['a.png']}));
    chat.timeline.state = const SessionState(id: 's', title: 'T', cwd: '/w');
    await expectLater(
      chat.retryLast(),
      throwsA(isA<DraftRecovery>()
          .having((e) => e.text, 'text', 'retry me')
          .having((e) => e.pictures, 'pictures', ['a.png'])),
    );
  });

  test('retryLast resumes a failed turn without rewinding files', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(jsonEncode({'result': 'started'}), 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'retry me', 'n': 0}));
    chat.timeline.apply(TimelineEvent('turn_end', {'status': 'error', 'turn': 3}));
    await chat.retryLast();

    expect(requests.single.url.path, '/api/sessions/s/resume');
    expect(jsonDecode(requests.single.body), {'turn': 3});
  });

  test('retryLast falls back to rewind on a server without resume', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/resume')) {
          return http.Response(jsonEncode({'error': 'Not found.'}), 404);
        }
        if (request.url.path.endsWith('/rewind')) {
          return http.Response(jsonEncode({'files': 0, 'conversation': true, 'overwritten': []}), 200);
        }
        return http.Response(jsonEncode({'result': 'ok'}), 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'retry me', 'n': 0}));
    chat.timeline.apply(TimelineEvent('turn_end', {'status': 'error', 'turn': 3}));
    await chat.retryLast();

    expect(requests.map((r) => r.url.path).where((p) => p.endsWith('/resume') || p.endsWith('/rewind') || p.endsWith('/message')), [
      '/api/sessions/s/resume',
      '/api/sessions/s/rewind',
      '/api/sessions/s/message',
    ]);
  });

  test('failed rewind does not restore a duplicate draft because the message is still there', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/rewind')) {
          return http.Response('{"error":"busy"}', 409);
        }
        return http.Response('{"result":"ok"}', 200);
      }),
    );
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.apply(TimelineEvent('user', {'text': 'keep me', 'n': 0}));
    chat.timeline.state = const SessionState(id: 's', title: 'T', cwd: '/w');
    await expectLater(chat.retryLast(), throwsA(isA<ApiException>()));
    expect(requests.where((r) => r.url.path.endsWith('/message')), isEmpty);
  });
}
