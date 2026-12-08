import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/chat/chat_screen.dart';
import 'package:freehand_app/ui/chat/message_view.dart';
import 'package:freehand_app/ui/onboarding/onboarding_screen.dart';
import 'package:freehand_app/ui/settings/settings_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

/// Renders the main screens into build/screenshots so a human can review the real layout
/// from a CI artifact instead of guessing from source.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final manrope = FontLoader('Manrope')..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
    final fraunces = FontLoader('Fraunces')
      ..addFont(rootBundle.load('assets/fonts/Fraunces.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Fraunces-Italic.ttf'));
    final mono = FontLoader('JetBrainsMono')..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
    final material = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([manrope.load(), fraunces.load(), mono.load(), material.load()]);
  });
  final dir = Directory('build/screenshots')..createSync(recursive: true);

  Future<void> shot(WidgetTester tester, String name, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.light,
          home: Scaffold(backgroundColor: AppPalette.light.bg, body: child),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 300));
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    // toImage waits on the raster thread; in a fake-async test that only completes inside runAsync.
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
    expect(bytes, isNotEmpty);
  }

  AppState fakeApp() {
    final state = AppState();
    state.client = FreehandClient(
      baseUrl: 'http://127.0.0.1:9',
      token: 'test',
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );
    state.settings = const SettingsSnapshot(
      credentials: [
        Credential(id: 'openai', label: 'OpenAI API key', present: true, detail: 'sk-…'),
      ],
      provider: 'openai-responses',
      model: 'gpt-6-astra',
      current: 'openai',
      ready: true,
      home: '/root/.freehand',
      version: '0.1.3',
      values: {},
      signin: {},
      mcp: const [],
      skills: [],
      paths: {},
    );
    state.overview = Overview.fromJson({
      'version': '0.1.3',
      'cwd': '/root/workspace',
      'home': '/root',
      'model': 'gpt-6-astra',
      'reasoning_effort': 'high',
      'service': 'OpenAI API',
      'connection': 'current',
      'no_project': {'path': null, 'name': 'No project', 'sessions': [], 'count': 0},
      'projects': [
        {
          'path': '/root/workspace',
          'name': 'workspace',
          'count': 2,
          'sessions': [
            {'id': 'a', 'title': 'Add pagination to the notes API', 'project': 'workspace', 'asked': 1765160000, 'busy': true},
            {'id': 'b', 'title': 'Fix flaky auth test', 'project': 'workspace', 'asked': 1765150000},
          ],
        },
      ],
      'pinned': [],
      'efforts': ['low', 'medium', 'high'],
      'ready': true,
      'git': true,
    });
    state.ready = true;
    return state;
  }

  testWidgets('screenshot: onboarding', (tester) async {
    final app = AppState();
    await shot(tester, '01-onboarding', ChangeNotifierProvider.value(value: app, child: const OnboardingScreen()));
  });

  testWidgets('screenshot: conversation', (tester) async {
    final app = fakeApp();
    final controller = ChatController(
      api: app.client!,
      session: const SessionRow(id: 'a', title: 'Add pagination to the notes API', project: 'workspace'),
    );
    controller.state = SessionState.fromJson({
      'id': 'a',
      'title': 'Add pagination to the notes API',
      'cwd': '/root/workspace',
      'project': 'workspace',
      'model': 'gpt-6-astra',
      'reasoning_effort': 'high',
      'busy': false,
      'context_tokens': 18400,
      'context_window': 500000,
      'cost': r'$0.18',
      'account': 'Using OpenAI API',
      'service': 'OpenAI API',
    });
    controller.timeline.reset(history: [
      TimelineEvent('user', {'text': 'Add cursor pagination to the notes endpoint, with tests.', 'n': 0}),
      TimelineEvent('tool_start', {'name': 'bash', 'args': {'command': 'rg "def list_notes" -n', 'description': 'Find the notes endpoint'}}),
      TimelineEvent('tool_end', {'name': 'bash', 'output': 'app/notes.py:42:def list_notes():', 'ok': true}),
      TimelineEvent('assistant', {'text': 'Found it. I will add a `cursor` parameter and cover the boundaries with tests.\n\n```python\ndef list_notes(cursor: str | None = None, limit: int = 50):\n    ...\n```\n\nThen I will run the suite.'}),
      TimelineEvent('tool_start', {'name': 'bash', 'args': {'command': 'pytest tests/test_notes.py -q', 'description': 'Run the notes tests'}}),
      TimelineEvent('tool_end', {'name': 'bash', 'output': '12 passed in 0.84s', 'ok': true}),
      TimelineEvent('assistant', {'text': 'Pagination is in and all 12 notes tests pass. The new cursor is opaque and stable across inserts.'}),
      TimelineEvent('turn_end', {'status': 'replied'}),
    ], state: controller.state);
    await shot(
      tester,
      '02-chat',
      ChangeNotifierProvider.value(
        value: app,
        child: ChatScreen(
          chat: controller,
          overview: app.overview,
          draftCwd: null,
          onDraftSend: (_, __, ___) async {},
          onProject: (_) {},
          onMenu: () {},
          onSettings: () {},
          onOpenWorkbench: () {},
          onQueryFiles: (_) {},
        ),
      ),
    );
  });

  testWidgets('screenshot: welcome', (tester) async {
    final app = fakeApp();
    await shot(
      tester,
      '03-welcome',
      ChangeNotifierProvider.value(
        value: app,
        child: ChatScreen(
          chat: null,
          overview: app.overview,
          draftCwd: '/root/workspace',
          onDraftSend: (_, __, ___) async {},
          onProject: (_) {},
          onMenu: () {},
          onSettings: () {},
          onOpenWorkbench: () {},
          onQueryFiles: (_) {},
        ),
      ),
    );
  });

  testWidgets('screenshot: settings', (tester) async {
    final app = fakeApp();
    await shot(tester, '04-settings', ChangeNotifierProvider.value(value: app, child: const SettingsScreen()));
  });

  testWidgets('screenshot: activity and tools', (tester) async {
    final entries = <ChatEntry>[
      ToolEntry(1, name: 'bash', args: {'command': 'ls -la', 'description': 'List the project'}, running: false, output: 'src\nREADME.md')..finishedAt = DateTime.now(),
      ToolEntry(2, name: 'bash', args: {'command': 'pytest -q', 'description': 'Run tests'}, running: false, output: '12 passed')..finishedAt = DateTime.now(),
      ThoughtEntry(3, text: 'The failure is in the fixture, not the endpoint.')..streaming = false,
    ];
    await shot(tester, '05-activity', Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(18), child: ActivityBlock(entries: entries))));
  });
}
