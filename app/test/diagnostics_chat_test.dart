import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Overview _overview() => const Overview(
      version: '0.1.5',
      cwd: '/workspace',
      home: '/root',
      model: 'test-model',
      reasoningEffort: 'high',
      modelsScope: 'scope',
      service: 'service',
      connection: 'current',
      projects: [],
      noProject: ProjectGroup(path: null, name: 'No project', sessions: []),
      sessions: [],
      pinned: [],
      efforts: ['low', 'high'],
      ready: true,
      git: false,
      theme: 'light',
      trust: true,
      projectsTotal: 1,
    );

class _Runtime extends RuntimeBridge {
  @override
  Future<String> logs() async => 'ready at http://127.0.0.1/?token=secret';
}

class _FakeAppState extends AppState {
  _FakeAppState({required this.chatController, super.runtime});
  final ChatController chatController;
  int refreshes = 0;

  @override
  Future<ChatController> createSession({String? cwd, bool noProject = false}) async => chatController;

  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

ChatController _chat(http.Client client) => ChatController(
      api: FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client),
      session: const SessionRow(id: 's', title: 'T', project: 'p'),
    );

void main() {
  test('Ask AI sends the prompt to a new session', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(jsonEncode({'result': 'ok'}), 200);
    });
    final chat = _chat(client);
    final app = _FakeAppState(chatController: chat, runtime: _Runtime())..overview = _overview();
    final result = await app.startDiagnosticsChat('diagnose this');
    expect(result, same(chat));
    final message = requests.single;
    expect(message.url.path, '/api/sessions/s/message');
    expect(jsonDecode(message.body)['text'], 'diagnose this');
  });

  test('Ask AI removes an orphan new chat when the first send fails', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/message')) {
        return http.Response('{"error":"provider down"}', 500);
      }
      return http.Response('{}', 200);
    });
    final chat = _chat(client);
    final app = _FakeAppState(chatController: chat, runtime: _Runtime())..overview = _overview();
    app.client = FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: client);
    await expectLater(app.startDiagnosticsChat('diagnose this'), throwsA(isA<ApiException>()));
    expect(requests.any((r) => r.url.path == '/api/sessions/s/delete'), isTrue);
    expect(app.refreshes, 1);
    expect(app.chat('s'), isNull);
  });
}
