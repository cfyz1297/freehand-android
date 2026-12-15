import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/data/runtime.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/common/connect_server_sheet.dart';
import 'package:freehand_app/ui/onboarding/onboarding_screen.dart';

import 'support/screen_test_helpers.dart';

class _Runtime extends RuntimeBridge {
  String? token;
  String log = 'engine log';

  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> saveToken(String value) async {
    token = value;
    return true;
  }

  @override
  Future<String?> loadToken() async => token;

  @override
  Future<bool> clearToken() async {
    token = null;
    return true;
  }

  @override
  Future<String> logs() async => log;

  @override
  Future<RuntimeStatus> status() async => RuntimeStatus.idle;
}

class _ConnectApp extends AppState {
  _ConnectApp({super.runtime});

  bool succeed = false;
  int calls = 0;
  String? lastUrl;

  @override
  Future<void> connectManual(String url, String token) async {
    calls++;
    lastUrl = url;
    if (!succeed) throw StateError('server unavailable');
    manual = true;
    runtime = RuntimeStatus(phase: 'running', url: url, token: token, installed: true);
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('onboarding shows engine log, install progress and server entry', (tester) async {
    useLargeScreen(tester);
    final runtime = _Runtime();
    final app = AppState(runtime: runtime);
    addTearDown(app.dispose);
    await tester.pumpWidget(screenApp(app, const OnboardingScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Set up Freehand'), findsOneWidget);

    await tester.tap(find.text('Show engine log'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Engine log'), findsOneWidget);
    expect(find.text('engine log'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 300));

    app.runtime = const RuntimeStatus(phase: 'installing', progress: 0.4, message: 'Unpacking');
    app.notifyListeners();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Unpacking'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);

    await tester.tap(find.text('Use a Freehand server instead'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Connect to Freehand'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('connect server sheet validates input, rolls back a failure and connects', (tester) async {
    final runtime = _Runtime();
    final app = _ConnectApp(runtime: runtime);
    addTearDown(app.dispose);
    await tester.pumpWidget(screenApp(
      app,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showConnectServerSheet(context),
              child: const Text('open connect'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open connect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect to Freehand'), findsOneWidget);

    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(find.text('Paste the token'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'http://example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'token');
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(find.textContaining('http:// is allowed only for localhost'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'http://127.0.0.1:4096');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(app.manual, isFalse);
    expect(app.calls, 1);
    expect(find.textContaining('server unavailable'), findsOneWidget);
    expect(find.text('Connect to Freehand'), findsOneWidget);

    app.succeed = true;
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(app.manual, isTrue);
    expect(app.calls, 2);
    expect(app.lastUrl, 'http://127.0.0.1:4096');
  });
}
