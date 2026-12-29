import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';

class _FakeClient extends FreehandClient {
  _FakeClient() : super(baseUrl: 'http://127.0.0.1:1', token: 't');

  final eventController = StreamController<TimelineEvent>.broadcast();
  final calls = <String>[];
  int createCalls = 0;
  int sessionCalls = 0;
  bool failSend = false;
  bool failInterrupt = false;
  bool failUnqueue = false;
  bool failSession = false;
  bool endEvents = false;
  String? lastText;
  String? lastMode;
  List<Map<String, String>> lastImages = const [];
  List<String> lastPictures = const [];
  String? lastTitle;
  String? lastCommand;
  bool? lastShare;
  String? lastConfigKey;
  Object? lastConfigValue;
  String? lastConfigConnection;
  String? lastQueueId;
  String? lastQuestionId;
  List<String>? lastAnswers;
  String? lastDraftCheck;
  List<String> lastDraftIds = const [];

  @override
  Future<String> createSession({String? cwd, bool noProject = false, String? worktree}) async {
    createCalls++;
    return 's';
  }

  @override
  Future<SessionDetail> session(String id) async {
    sessionCalls++;
    if (failSession) throw ApiException('load failed');
    return const SessionDetail(
      state: SessionState(id: 's', title: 'Server title', cwd: '/w'),
      history: [],
    );
  }

  @override
  Stream<TimelineEvent> events(String session, {int? after}) =>
      endEvents ? const Stream.empty() : eventController.stream;

  @override
  Future<void> sendMessage(
    String id,
    String text, {
    String mode = 'steer',
    List<Map<String, String>> images = const [],
    List<String> pictures = const [],
  }) async {
    calls.add('send');
    lastText = text;
    lastMode = mode;
    lastImages = images;
    lastPictures = pictures;
    if (failSend) throw ApiException('send failed');
  }

  @override
  Future<void> interrupt(String id) async {
    calls.add('interrupt');
    if (failInterrupt) throw ApiException('stop failed');
  }

  @override
  Future<void> answerQuestion(String id, String requestId, List<String>? answers) async {
    calls.add('answer');
    lastQuestionId = requestId;
    lastAnswers = answers;
  }

  @override
  Future<void> reportQuestionDrafts(String id, String check, List<String> ids) async {
    calls.add('drafts');
    lastDraftCheck = check;
    lastDraftIds = ids;
  }

  @override
  Future<SessionState> unqueue(String id, {String text = '', String queueId = ''}) async {
    calls.add('unqueue');
    lastQueueId = queueId;
    if (failUnqueue) throw ApiException('queue failed');
    return const SessionState(id: 's', title: 'Server title', cwd: '/w', model: 'queued-model');
  }

  @override
  Future<SessionState> configure(String id, String key, Object? value, {String? connection}) async {
    calls.add('configure');
    lastConfigKey = key;
    lastConfigValue = value;
    lastConfigConnection = connection;
    return SessionState(id: 's', title: 'Server title', cwd: '/w', model: 'configured', connection: connection ?? 'current');
  }

  @override
  Future<void> rename(String id, String title) async {
    calls.add('rename');
    lastTitle = title;
  }

  @override
  Future<void> shell(String id, String command, {bool share = true}) async {
    calls.add('shell');
    lastCommand = command;
    lastShare = share;
  }
}

class _FakeAppState extends AppState {
  int refreshes = 0;

  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('createSession loads the new chat exactly once', () async {
    final client = _FakeClient();
    final app = _FakeAppState()..client = client;
    final chat = await app.createSession();
    expect(client.createCalls, 1);
    expect(client.sessionCalls, 2);
    expect(app.chat('s'), same(chat));
    expect(chat.loading, isFalse);
    app.dispose();
    await client.eventController.close();
  });

  test('send trims text, allows image-only turns and supports interrupt mode', () async {
    final client = _FakeClient();
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    chat.timeline.suggestion = 'old suggestion';

    await chat.send('  hello  ');
    expect(client.calls, ['send']);
    expect(client.lastText, 'hello');
    expect(client.lastMode, 'steer');
    expect(chat.timeline.suggestion, isNull);

    await chat.send('   ');
    expect(client.calls, ['send']);

    await chat.send('', images: [
      {'name': 'a.png'},
    ]);
    expect(client.calls, ['send', 'send']);
    expect(client.lastImages, [
      {'name': 'a.png'},
    ]);

    await chat.send('stop now', mode: 'interrupt');
    expect(client.calls, ['send', 'send', 'interrupt', 'send']);
    expect(client.lastText, 'stop now');
    expect(client.lastMode, 'steer');
    chat.dispose();
    await client.eventController.close();
  });

  test('send surfaces API errors and clears the error after a successful send', () async {
    final client = _FakeClient()..failSend = true;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    await expectLater(chat.send('fail'), throwsA(isA<ApiException>()));
    expect(chat.error, 'send failed');

    client.failSend = false;
    await chat.send('ok');
    expect(chat.error, isNull);
    chat.dispose();
    await client.eventController.close();
  });

  test('state controls update the session and timeline', () async {
    final client = _FakeClient();
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );

    await chat.unqueue(text: 'queued', queueId: 'q1');
    expect(client.lastQueueId, 'q1');
    expect(chat.state!.model, 'queued-model');
    expect(chat.timeline.state, same(chat.state));

    await chat.configure('model', 'gpt-6');
    expect(client.lastConfigKey, 'model');
    expect(client.lastConfigValue, 'gpt-6');
    expect(chat.state!.model, 'configured');
    expect(chat.timeline.state, same(chat.state));

    await chat.configure('model', 'other-model', connection: 'conn2');
    expect(client.lastConfigConnection, 'conn2');
    expect(chat.state!.connection, 'conn2');

    await chat.rename('Renamed');
    expect(chat.session.title, 'Renamed');
    expect(chat.timeline.title, 'Renamed');
    chat.setTitle('Next');
    expect(chat.session.title, 'Next');
    expect(chat.timeline.title, 'Next');

    await chat.shell('ls -la', share: false);
    expect(client.lastCommand, 'ls -la');
    expect(client.lastShare, isFalse);
    chat.dispose();
    await client.eventController.close();
  });

  test('unqueue and interrupt failures are surfaced without throwing', () async {
    final client = _FakeClient()
      ..failUnqueue = true
      ..failInterrupt = true;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    await chat.unqueue();
    expect(chat.error, 'queue failed');
    await chat.interrupt();
    expect(chat.error, 'stop failed');
    chat.dispose();
    await client.eventController.close();
  });

  test('question drafts are reported and answers go to the engine', () async {
    final client = _FakeClient();
    var refreshes = 0;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
      onRefreshList: () async {
        refreshes++;
      },
    );
    await chat.load();
    client.eventController.add(TimelineEvent('questions_changed', {
      'state': {
        'id': 's',
        'cwd': '/w',
        'questions': [
          {
            'id': 'q1',
            'questions': [
              {'title': 'Ready?'}
            ],
          },
        ],
      },
    }));
    await settle();
    expect(refreshes, 1);
    chat.markQuestionDraft('q1', true);
    client.eventController.add(TimelineEvent('question_drafts', {'check': 'c1'}));
    await settle();
    expect(client.lastDraftCheck, 'c1');
    expect(client.lastDraftIds, ['q1']);

    await chat.answerQuestion('q1', ['Yes']);
    expect(client.lastQuestionId, 'q1');
    expect(client.lastAnswers, ['Yes']);
    chat.dispose();
    await client.eventController.close();
  });

  test('load applies history and forwards live stream events', () async {
    final client = _FakeClient();
    final titles = <String>[];
    var refreshes = 0;
    String? finished;
    String? failed;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'Old title', project: 'p'),
      onTitle: titles.add,
      onRefreshList: () async {
        refreshes++;
      },
      onFinished: (title) => finished = title,
      onFailed: (message) => failed = message,
    );

    await chat.load();
    expect(chat.loading, isFalse);
    expect(chat.session.title, 'Server title');
    expect(chat.session.project, 'p');
    expect(chat.state!.title, 'Server title');

    client.eventController.add(TimelineEvent('hello', {
      'state': {'id': 's', 'title': 'Live title', 'cwd': '/w'},
    }));
    await settle();
    expect(chat.connected, isTrue);
    expect(chat.state!.title, 'Live title');

    client.eventController.add(TimelineEvent('title', {'title': 'Renamed'}));
    await settle();
    expect(chat.timeline.title, 'Renamed');
    expect(chat.session.title, 'Renamed');
    expect(titles, ['Renamed']);

    client.eventController.add(TimelineEvent('turn_end', {'status': 'replied'}));
    await settle();
    expect(refreshes, 1);
    expect(finished, 'Renamed');

    client.eventController.add(TimelineEvent('error', {'error': 'boom'}));
    await settle();
    expect(failed, 'boom');
    chat.dispose();
    await client.eventController.close();
  });

  test('load failure records the error and schedules a reconnect', () async {
    final client = _FakeClient()..failSession = true;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    await chat.load();
    expect(chat.loading, isFalse);
    expect(chat.error, 'load failed');
    expect(chat.retryCount, 1);
    chat.dispose();
    await client.eventController.close();
  });

  test('stream errors schedule a reconnect without throwing', () async {
    final client = _FakeClient();
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    await chat.load();
    client.eventController.addError(ApiException('stream failed'));
    await settle();
    expect(chat.connected, isFalse);
    expect(chat.error, 'stream failed');
    expect(chat.retryCount, 1);
    chat.dispose();
    await client.eventController.close();
  });

  testWidgets('an ended event stream reconnects and reloads the session', (tester) async {
    final client = _FakeClient()..endEvents = true;
    final chat = ChatController(
      api: client,
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );
    await chat.load();
    expect(client.sessionCalls, 1);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
    expect(client.sessionCalls, 2);
    chat.dispose();
    await client.eventController.close();
  });
}
