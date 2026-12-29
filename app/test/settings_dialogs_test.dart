import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/state/chat_controller.dart';
import 'package:freehand_app/ui/settings/settings_screen.dart';
import 'package:freehand_app/ui/common/section.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

class _FakeRuntime extends RuntimeBridge {
  int resets = 0;

  @override
  Future<RuntimeStatus> resetRuntime({bool deleteData = false}) async {
    resets++;
    return const RuntimeStatus(phase: 'notInstalled');
  }

  @override
  Future<String> logs() async => '';
}

class _AiAppState extends AppState {
  _AiAppState({required this.chatController, required RuntimeBridge runtime}) : super(runtime: runtime);
  final ChatController chatController;
  int calls = 0;
  String? prompt;
  ChatController? lastActive;

  @override
  Future<ChatController> startDiagnosticsChat(String prompt) async {
    calls++;
    this.prompt = prompt;
    return chatController;
  }

  @override
  ChatController? get activeChat => lastActive;

  @override
  void setActiveChat(ChatController? chat) => lastActive = chat;
}

Widget wrap(AppState app) => ChangeNotifierProvider<AppState>.value(
      value: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const SettingsScreen(),
      ),
    );

Future<void> scrollTo(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(find.text(text), 300, scrollable: find.byType(Scrollable).first);
  await tester.pump();
}

void main() {
  testWidgets('destructive local data deletion asks for confirmation', (tester) async {
    final runtime = _FakeRuntime();
    final app = AppState(runtime: runtime);
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Delete local data');
    await tester.tap(find.text('Delete local data'));
    await tester.pumpAndSettle();
    expect(find.text('Delete all local data?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(runtime.resets, 0);
  });

  testWidgets('diagnostics describes the ZIP before sharing', (tester) async {
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Diagnostics');
    await tester.tap(find.text('Diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('Share diagnostics?'), findsOneWidget);
    expect(find.textContaining('review before sending'), findsOneWidget);
    expect(find.text('Ask AI'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('diagnostics Ask AI starts a chat and makes it active', (tester) async {
    final chat = ChatController(
      api: FreehandClient(
        baseUrl: 'http://127.0.0.1:1',
        token: 't',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      ),
      session: const SessionRow(id: 'diagnostics', title: 'T', project: 'p'),
    );
    final app = _AiAppState(chatController: chat, runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Diagnostics');
    await tester.tap(find.text('Diagnostics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask AI'));
    await tester.pumpAndSettle();
    expect(app.calls, 1);
    expect(app.prompt, isNotEmpty);
    expect(app.lastActive, same(chat));
  });

  testWidgets('read aloud language is selectable and persisted in state', (tester) async {
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Read aloud language');
    await tester.tap(find.text('Read aloud language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский').last);
    await tester.pumpAndSettle();
    expect(app.voiceLocale, 'ru');
  });

  testWidgets('reading voice lists system voices and saves the picked one', (tester) async {
    const channel = MethodChannel('io.github.cfyz1297.freehand/voice');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'voices') {
        return [
          {'name': 'en-us-1', 'locale': 'en-US', 'local': true},
        ];
      }
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Reading voice');
    await tester.tap(find.text('Reading voice'));
    await tester.pumpAndSettle();
    expect(find.text('en-US · en-us-1'), findsOneWidget);
    await tester.tap(find.text('en-US · en-us-1'));
    await tester.pumpAndSettle();
    expect(app.voiceName, 'en-us-1');
  });

  testWidgets('recognition service lists installed services and saves the picked one', (tester) async {
    const channel = MethodChannel('io.github.cfyz1297.freehand/speech');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'services') {
        return [
          {'id': 'com.test/.Recognizer', 'label': 'Test recognizer', 'package': 'com.test'},
        ];
      }
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Recognition service');
    await tester.tap(find.text('Recognition service'));
    await tester.pumpAndSettle();
    expect(find.text('Test recognizer'), findsOneWidget);
    await tester.tap(find.text('Test recognizer'));
    await tester.pumpAndSettle();
    expect(app.speechService, 'com.test/.Recognizer');
  });

  testWidgets('settings search jumps to the matching row', (tester) async {
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await tester.tap(find.byTooltip('Search settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Diagnostics');
    await tester.pump();
    final result = find.descendant(of: find.byType(ListView), matching: find.text('Diagnostics'));
    expect(result, findsOneWidget);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.text('Diagnostics'), findsOneWidget);
    final rect = tester.getRect(find.text('Diagnostics'));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(600));
  });

  testWidgets('settings switches and chat text size update the state', (tester) async {
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    await scrollTo(tester, 'Chat text size');
    await tester.tap(find.text('Chat text size'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('115%'));
    await tester.pumpAndSettle();
    expect(app.chatScale, 1.15);

    Finder rowSwitch(String title) => find.descendant(
          of: find.ancestor(of: find.text(title), matching: find.byType(SettingsRow)),
          matching: find.byType(Switch),
        );
    await scrollTo(tester, 'Haptics');
    await tester.tap(rowSwitch('Haptics'));
    await tester.pump();
    expect(app.haptics, isFalse);
    await tester.tap(rowSwitch('Sounds'));
    await tester.pump();
    expect(app.sounds, isTrue);
    await scrollTo(tester, 'Send with hardware Enter');
    await tester.tap(rowSwitch('Send with hardware Enter'));
    await tester.pump();
    expect(app.enterSends, isTrue);
    await scrollTo(tester, 'Turn finished');
    await tester.tap(rowSwitch('Turn finished'));
    await tester.pump();
    expect(app.notifyFinished, isFalse);
    await tester.tap(rowSwitch('Errors and stops'));
    await tester.pump();
    expect(app.notifyFailed, isFalse);
  });

  testWidgets('settings keep one models/keys entry and one plan limits entry', (tester) async {
    final app = AppState(runtime: _FakeRuntime());
    await tester.pumpWidget(wrap(app));
    expect(find.text('Models & keys'), findsOneWidget);
    expect(find.text('Provider connections'), findsNothing);

    await tester.tap(find.byTooltip('Search settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Plan limits');
    await tester.pump();
    expect(
      find.descendant(of: find.byType(ListView), matching: find.text('Plan limits')),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'connections');
    await tester.pump();
    expect(
      find.descendant(of: find.byType(ListView), matching: find.text('Models & keys')),
      findsOneWidget,
    );
    expect(find.text('Provider connections'), findsNothing);
  });
}
