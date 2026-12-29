import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/chat/chat_screen.dart';
import 'package:freehand_app/ui/sessions/session_drawer.dart';
import 'package:freehand_app/ui/shell/home_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRuntime extends RuntimeBridge {
  String? storedToken;

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> saveToken(String token) async {
    storedToken = token;
    return true;
  }

  @override
  Future<String?> loadToken() async => storedToken;

  @override
  Future<bool> clearToken() async {
    storedToken = null;
    return true;
  }
}

class _OldClient extends FreehandClient {
  _OldClient() : super(baseUrl: 'http://127.0.0.1:1', token: 'old');

  final eventController = StreamController<TimelineEvent>.broadcast();

  @override
  Future<SessionDetail> session(String id) async => const SessionDetail(
        state: SessionState(id: 'old', title: 'Old chat', cwd: '/old'),
        history: [],
      );

  @override
  Stream<TimelineEvent> events(String session, {int? after}) => eventController.stream;
}

class _GatedCreateClient extends FreehandClient {
  _GatedCreateClient() : super(baseUrl: 'http://127.0.0.1:1', token: 'old');

  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<String> createSession({String? cwd, bool noProject = false, String? worktree}) async {
    if (!started.isCompleted) started.complete();
    await release.future;
    return 'orphan';
  }
}

class _GatedLoadClient extends FreehandClient {
  _GatedLoadClient() : super(baseUrl: 'http://127.0.0.1:1', token: 'old');

  final secondSessionStarted = Completer<void>();
  final release = Completer<void>();
  final eventController = StreamController<TimelineEvent>.broadcast();
  int sessionCalls = 0;

  @override
  Future<String> createSession({String? cwd, bool noProject = false, String? worktree}) async => 'new';

  @override
  Future<SessionDetail> session(String id) async {
    sessionCalls++;
    if (sessionCalls > 1) {
      if (!secondSessionStarted.isCompleted) secondSessionStarted.complete();
      await release.future;
    }
    return SessionDetail(
      state: SessionState(id: id, title: 'New chat', cwd: '/w'),
      history: const [],
    );
  }

  @override
  Stream<TimelineEvent> events(String session, {int? after}) => eventController.stream;
}

class _RefreshClient extends FreehandClient {
  _RefreshClient(this._overview, {this.gate, this.failModels = false})
      : super(baseUrl: 'http://127.0.0.1:1', token: 't');

  final Overview _overview;
  final Completer<void>? gate;
  final bool failModels;
  final started = Completer<void>();
  int settingsCalls = 0;
  int modelsCalls = 0;

  @override
  Future<Overview> overview({
    String? cwd,
    int projects = 40,
    List<String>? every,
    bool allNoProject = false,
  }) async {
    if (!started.isCompleted) started.complete();
    if (gate != null) await gate!.future;
    return _overview;
  }

  @override
  Future<SettingsSnapshot> settings({String? cwd}) async {
    settingsCalls++;
    return SettingsSnapshot.fromJson(_settingsJson());
  }

  @override
  Future<ModelsReply> models({String? cwd, String? connection}) async {
    modelsCalls++;
    if (failModels) throw const FormatException('bad models payload');
    return const ModelsReply(models: [], current: 'test-model', modelsScope: '', efforts: {});
  }
}

class _ShellClient extends FreehandClient {
  _ShellClient({this.sessionId = 'chat'}) : super(baseUrl: 'http://127.0.0.1:1', token: 't');

  final eventController = StreamController<TimelineEvent>.broadcast();
  final String sessionId;

  @override
  Future<SessionDetail> session(String id) async => SessionDetail(
        state: SessionState(id: sessionId, title: 'Chat title', cwd: '/w'),
        history: const [],
      );

  @override
  Stream<TimelineEvent> events(String session, {int? after}) => eventController.stream;

  @override
  Future<List<SlashCommand>> commands({String? cwd, String? session}) async => const [];

  @override
  Future<List<String>> files({String? cwd, String q = ''}) async => const [];
}

class _PaletteClient extends _ShellClient {
  _PaletteClient({
    super.sessionId,
    required this.commandsResult,
    required this.filesResult,
    this.gate,
  });

  final List<SlashCommand> commandsResult;
  final List<String> filesResult;
  final Completer<void>? gate;
  final commandsStarted = Completer<void>();

  @override
  Future<List<SlashCommand>> commands({String? cwd, String? session}) async {
    if (!commandsStarted.isCompleted) commandsStarted.complete();
    if (gate != null) await gate!.future;
    return commandsResult;
  }

  @override
  Future<List<String>> files({String? cwd, String q = ''}) async => filesResult;
}

class _RemovalClient extends _ShellClient {
  int commandsCalls = 0;
  int filesCalls = 0;
  final secondCommandsStarted = Completer<void>();
  final secondCommandsRelease = Completer<void>();

  @override
  Future<List<SlashCommand>> commands({String? cwd, String? session}) async {
    commandsCalls++;
    if (commandsCalls == 1) {
      return const [SlashCommand(name: 'old', description: 'old command')];
    }
    if (commandsCalls == 2) {
      if (!secondCommandsStarted.isCompleted) secondCommandsStarted.complete();
      await secondCommandsRelease.future;
      return const [SlashCommand(name: 'stale', description: 'stale command')];
    }
    return const [];
  }

  @override
  Future<List<String>> files({String? cwd, String q = ''}) async {
    filesCalls++;
    return filesCalls <= 2 ? const ['old.txt'] : const [];
  }
}

class _QueryClient extends _ShellClient {
  final requests = <String, Completer<List<String>>>{};

  @override
  Future<List<String>> files({String? cwd, String q = ''}) {
    final completer = Completer<List<String>>();
    requests[q] = completer;
    return completer.future;
  }
}

Map<String, Object?> _overviewJson({String model = 'test-model', String cwd = '/w'}) => {
      'version': '0.1.5',
      'cwd': cwd,
      'home': '/root',
      'model': model,
      'reasoning_effort': 'high',
      'service': 'service',
      'connection': 'current',
      'no_project': {'path': null, 'name': 'No project', 'sessions': []},
      'projects': [],
      'pinned': [],
      'efforts': [],
      'ready': true,
      'git': false,
    };

Map<String, Object?> _settingsJson() => {
      'credentials': [],
      'provider': 'openai',
      'model': 'test-model',
      'current': 'openai',
      'ready': true,
      'home': '/root',
      'version': '0.1.5',
      'values': {},
      'signin': {},
      'mcp': [],
      'skills': [],
      'paths': {},
    };

Future<void> _serve(HttpServer server) async {
  server.listen((request) async {
    request.response.headers.contentType = ContentType.json;
    Object body;
    switch (request.uri.path) {
      case '/api/ping':
        body = {'ok': true};
        break;
      case '/api/state':
        body = _overviewJson();
        break;
      case '/api/settings':
        body = _settingsJson();
        break;
      case '/api/models':
        body = {'models': [], 'current': 'test-model', 'models_scope': '', 'efforts': {}};
        break;
      default:
        request.response.statusCode = HttpStatus.notFound;
        body = {'error': 'not found'};
        break;
    }
    request.response.write(jsonEncode(body));
    await request.response.close();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('switching chats disposes idle inactive controllers but keeps busy background ones', () {
    final app = AppState()..client = _OldClient();
    final idle = app.chatFor(const SessionRow(id: 'idle', title: 'Idle', project: 'p'), loadImmediately: false);
    final busy = app.chatFor(const SessionRow(id: 'busy', title: 'Busy', project: 'p'), loadImmediately: false)
      ..state = const SessionState(id: 'busy', title: 'Busy', cwd: '/w', busy: true);
    final active = app.chatFor(const SessionRow(id: 'active', title: 'Active', project: 'p'), loadImmediately: false);
    expect(idle, isNotNull);
    app.setActiveChat(active);
    expect(app.chat('idle'), isNull);
    expect(app.chat('busy'), same(busy));
    expect(app.chat('active'), same(active));
    app.setActiveChat(null);
    expect(app.chat('busy'), isNotNull);
    expect(app.chat('active'), isNull);
    app.dispose();
  });

  test('connecting to another server drops chats bound to the old client', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    await _serve(server);

    final oldClient = _OldClient();
    final app = AppState(runtime: _FakeRuntime())..client = oldClient;
    final chat = app.chatFor(const SessionRow(id: 'old', title: 'Old chat', project: 'p'));
    app.setActiveChat(chat);
    expect(app.activeChat, same(chat));

    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    try {
      await app.connectManual('http://127.0.0.1:${server.port}', 'new-token');
    } finally {
      HttpOverrides.global = previousOverrides;
    }
    expect(app.ready, isTrue);
    expect(app.chat('old'), isNull);
    expect(app.activeChat, isNull);
    expect(app.client, isNot(same(oldClient)));
    expect(app.client!.token, 'new-token');

    app.dispose();
    await oldClient.eventController.close();
  });

  test('createSession aborts when the client changes before the session exists', () async {
    final client = _GatedCreateClient();
    final app = AppState()..client = client;
    final future = app.createSession();
    await client.started.future;
    app.client = null;
    client.release.complete();
    await expectLater(
      future,
      throwsA(isA<ApiException>().having(
        (e) => e.message,
        'message',
        contains('connection changed'),
      )),
    );
    expect(app.chat('orphan'), isNull);
    app.dispose();
  });

  test('createSession discards a chat whose history finished after the client changed', () async {
    final client = _GatedLoadClient();
    final app = AppState()..client = client;
    final future = app.createSession();
    await client.secondSessionStarted.future;
    expect(app.chat('new'), isNotNull);
    app.client = null;
    client.release.complete();
    await expectLater(
      future,
      throwsA(isA<ApiException>().having(
        (e) => e.message,
        'message',
        contains('connection changed'),
      )),
    );
    expect(app.chat('new'), isNull);
    app.dispose();
    await client.eventController.close();
  });

  test('failed manual switch keeps the previous connection and credentials', () async {
    SharedPreferences.setMockInitialValues({'manual_url': 'https://old.example'});
    final prefs = await SharedPreferences.getInstance();
    final runtime = _FakeRuntime()..storedToken = 'old-token';
    final oldClient = _OldClient();
    final app = AppState(runtime: runtime, prefs: prefs)
      ..client = oldClient
      ..manual = true
      ..ready = true
      ..error = 'old error';
    final chat = app.chatFor(const SessionRow(id: 'old', title: 'Old chat', project: 'p'));
    app.setActiveChat(chat);

    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    try {
      await expectLater(app.connectManual('http://127.0.0.1:1', 'new-token'), throwsA(isA<StateError>()));
    } finally {
      HttpOverrides.global = previousOverrides;
    }
    expect(app.client, same(oldClient));
    expect(app.chat('old'), same(chat));
    expect(app.activeChat, same(chat));
    expect(app.manual, isTrue);
    expect(app.ready, isTrue);
    expect(app.error, 'old error');
    expect(runtime.storedToken, 'old-token');
    expect(prefs.getString('manual_url'), 'https://old.example');

    app.dispose();
    await oldClient.eventController.close();
  });

  test('logout while connecting cancels the attempt and leaves credentials cleared', () async {
    SharedPreferences.setMockInitialValues({'manual_url': 'https://old.example'});
    final prefs = await SharedPreferences.getInstance();
    final runtime = _FakeRuntime()..storedToken = 'old-token';
    final oldClient = _OldClient();
    final app = AppState(runtime: runtime, prefs: prefs)
      ..client = oldClient
      ..manual = true
      ..ready = true
      ..runtime = const RuntimeStatus(
        phase: 'running',
        url: 'https://old.example',
        token: 'old-token',
        installed: true,
      );
    final chat = app.chatFor(const SessionRow(id: 'old', title: 'Old chat', project: 'p'));
    app.setActiveChat(chat);

    final pingStarted = Completer<void>();
    final releasePing = Completer<void>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (request.uri.path == '/api/ping') {
        if (!pingStarted.isCompleted) pingStarted.complete();
        await releasePing.future;
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'ok': true}));
      await request.response.close();
    });

    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    try {
      final connecting = app.connectManual('http://127.0.0.1:${server.port}', 'new-token');
      await pingStarted.future;
      await app.logoutManual();
      expect(app.client, isNull);
      expect(app.runtime.token, isNull);
      expect(app.runtime.url, isNull);
      expect(runtime.storedToken, isNull);
      expect(prefs.getString('manual_url'), isNull);
      final expectation = expectLater(
        connecting,
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('cancelled'))),
      );
      releasePing.complete();
      await expectation;
    } finally {
      HttpOverrides.global = previousOverrides;
    }
    expect(app.client, isNull);
    expect(app.manual, isFalse);
    expect(app.ready, isFalse);
    expect(app.chat('old'), isNull);
    expect(app.activeChat, isNull);
    expect(app.runtime.token, isNull);
    expect(app.runtime.url, isNull);
    expect(runtime.storedToken, isNull);
    expect(prefs.getString('manual_url'), isNull);

    app.dispose();
    await oldClient.eventController.close();
  });

  test('stale refresh from the old client does not overwrite the new server state', () async {
    final gate = Completer<void>();
    final oldClient = _RefreshClient(Overview.fromJson(_overviewJson(model: 'old-model')), gate: gate);
    final newClient = _RefreshClient(Overview.fromJson(_overviewJson(model: 'new-model')));
    final app = AppState()..client = oldClient;
    final stale = app.refresh();
    await oldClient.started.future;
    app.client = newClient;
    await app.refresh();
    expect(app.overview!.model, 'new-model');
    expect(app.ready, isTrue);
    expect(app.loading, isFalse);
    gate.complete();
    await stale;
    expect(app.overview!.model, 'new-model');
    expect(app.ready, isTrue);
    oldClient.close();
    app.dispose();
  });

  test('failed refresh does not mix new overview and settings with old models', () async {
    final client = _RefreshClient(Overview.fromJson(_overviewJson(model: 'new-model')), failModels: true);
    final app = AppState()..client = client;
    app.overview = Overview.fromJson(_overviewJson(model: 'old-model'));
    app.ready = true;
    await app.refresh();
    expect(app.overview!.model, 'old-model');
    expect(app.settings, isNull);
    expect(app.models, isNull);
    expect(app.error, contains('bad models payload'));
    app.dispose();
  });

  test('disposing during refresh does not notify the disposed state', () async {
    final gate = Completer<void>();
    final client = _RefreshClient(Overview.fromJson(_overviewJson()), gate: gate);
    final app = AppState()..client = client;
    final stale = app.refresh();
    await client.started.future;
    app.dispose();
    gate.complete();
    await stale;
  });

  test('refreshOverview updates the sidebar without reloading settings or models', () async {
    final client = _RefreshClient(Overview.fromJson(_overviewJson(model: 'sidebar-model')));
    final app = AppState()..client = client;
    await app.refreshOverview();
    expect(app.overview!.model, 'sidebar-model');
    expect(client.settingsCalls, 0);
    expect(client.modelsCalls, 0);
    app.dispose();
  });

  testWidgets('HomeShell drops the chat when the active connection clears it', (tester) async {
    final client = _PaletteClient(
      commandsResult: const [SlashCommand(name: 'old', description: 'old command')],
      filesResult: const ['old.txt'],
    );
    final app = AppState()..client = client;
    app.overview = Overview.fromJson(_overviewJson());
    app.ready = true;
    final chat = app.chatFor(const SessionRow(id: 'chat', title: 'Chat title', project: 'workspace'));
    app.setActiveChat(chat);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    app.notifyListeners();
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).chat, same(chat));
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).commands.map((e) => e.name), ['old']);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).draftCwd, '/w');

    await app.disconnect();
    await tester.pump();
    final screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(screen.chat, isNull);
    expect(screen.commands, isEmpty);
    expect(screen.files, isEmpty);
    expect(screen.draftCwd, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    await client.eventController.close();
  });

  testWidgets('HomeShell discards a palette response from the previous client', (tester) async {
    final gate = Completer<void>();
    final oldClient = _PaletteClient(
      sessionId: 'oldchat',
      commandsResult: const [SlashCommand(name: 'old', description: 'old command')],
      filesResult: const ['old.txt'],
      gate: gate,
    );
    final app = AppState()..client = oldClient;
    app.overview = Overview.fromJson(_overviewJson());
    app.ready = true;
    final oldChat = app.chatFor(const SessionRow(id: 'oldchat', title: 'Old chat', project: 'workspace'));
    app.setActiveChat(oldChat);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    app.notifyListeners();
    await tester.pump();
    await oldClient.commandsStarted.future;

    final newClient = _PaletteClient(
      sessionId: 'newchat',
      commandsResult: const [SlashCommand(name: 'new', description: 'new command')],
      filesResult: const ['new.txt'],
    );
    app.client = newClient;
    final newChat = app.chatFor(const SessionRow(id: 'newchat', title: 'New chat', project: 'workspace'));
    app.setActiveChat(newChat);
    app.notifyListeners();
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).commands.map((e) => e.name), ['new']);

    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).commands.map((e) => e.name), ['new']);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).files, ['new.txt']);

    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    oldClient.close();
    await oldClient.eventController.close();
    await newClient.eventController.close();
  });

  testWidgets('HomeShell clears palette and invalidates it when the active session is removed', (tester) async {
    final client = _RemovalClient();
    final app = AppState()..client = client;
    app.overview = Overview.fromJson(_overviewJson());
    app.ready = true;
    final chat = app.chatFor(const SessionRow(id: 'chat', title: 'Chat title', project: 'workspace'));
    app.setActiveChat(chat);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    app.notifyListeners();
    await tester.pump();
    await client.secondCommandsStarted.future;
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).commands.map((e) => e.name), ['old']);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).files, ['old.txt']);

    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final drawer = tester.widget<SessionDrawer>(find.byType(SessionDrawer));
    drawer.onSessionRemoved?.call('chat');
    await tester.pump();
    var screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(screen.chat, isNull);
    expect(screen.commands, isEmpty);
    expect(screen.files, isEmpty);

    client.secondCommandsRelease.complete();
    await tester.pump();
    await tester.pump();
    screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(screen.commands, isEmpty);
    expect(screen.files, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    await client.eventController.close();
  });

  testWidgets('HomeShell ignores an older file query response', (tester) async {
    final client = _QueryClient();
    final app = AppState()..client = client;
    app.overview = Overview.fromJson(_overviewJson());
    app.ready = true;
    final chat = app.chatFor(const SessionRow(id: 'chat', title: 'Chat title', project: 'workspace'));
    app.setActiveChat(chat);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    app.notifyListeners();
    await tester.pump();

    var screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    screen.onQueryFiles('first');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(client.requests.containsKey('first'), isTrue);
    screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    screen.onQueryFiles('second');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(client.requests.containsKey('second'), isTrue);

    client.requests['second']!.complete(const ['second.txt']);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).files, ['second.txt']);
    client.requests['first']!.complete(const ['first.txt']);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).files, ['second.txt']);

    if (!client.requests['']!.isCompleted) client.requests['']!.complete(const []);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    await client.eventController.close();
  });

  testWidgets('HomeShell resets the draft palette when the server changes without an active chat', (tester) async {
    final oldClient = _PaletteClient(
      commandsResult: const [SlashCommand(name: 'old', description: 'old command')],
      filesResult: const ['old.txt'],
    );
    final app = AppState()..client = oldClient;
    app.overview = Overview.fromJson(_overviewJson(cwd: '/old'));
    app.ready = true;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    var screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(screen.chat, isNull);
    expect(screen.draftCwd, '/old');
    expect(screen.commands.map((e) => e.name), ['old']);

    final newClient = _PaletteClient(
      commandsResult: const [SlashCommand(name: 'new', description: 'new command')],
      filesResult: const ['new.txt'],
    );
    app.client = newClient;
    app.overview = Overview.fromJson(_overviewJson(cwd: '/new'));
    app.notifyListeners();
    await tester.pump();
    await tester.pump();
    screen = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(screen.chat, isNull);
    expect(screen.draftCwd, '/new');
    expect(screen.commands.map((e) => e.name), ['new']);
    expect(screen.files, ['new.txt']);

    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    oldClient.close();
    await oldClient.eventController.close();
    await newClient.eventController.close();
  });
}
