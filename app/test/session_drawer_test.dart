import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:freehand_app/ui/sessions/session_drawer.dart';

class _FakeAppState extends AppState {
  final archived = <String>[];
  final deleted = <String>[];
  final pinnedCalls = <(List<String>, bool)>[];

  @override
  Future<void> archiveSessions(Iterable<String> ids, {void Function(String id)? onRemoved}) async {
    archived.addAll(ids);
    for (final id in ids) {
      onRemoved?.call(id);
    }
  }

  @override
  Future<void> deleteSessions(Iterable<String> ids, {void Function(String id)? onRemoved}) async {
    deleted.addAll(ids);
    for (final id in ids) {
      onRemoved?.call(id);
    }
  }

  @override
  Future<void> pinSessions(Iterable<String> ids, bool pinned) async {
    pinnedCalls.add((ids.toList(), pinned));
  }
}

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

Overview overviewWith(List<SessionRow> rows) => Overview(
      version: '0.1.5',
      cwd: '/workspace',
      home: '/root',
      model: 'test-model',
      reasoningEffort: 'high',
      modelsScope: 'scope',
      service: 'service',
      connection: 'current',
      projects: const [],
      noProject: ProjectGroup(path: null, name: 'No project', sessions: rows),
      sessions: rows,
      pinned: const [],
      efforts: const ['low', 'high'],
      ready: true,
      git: false,
      theme: 'light',
      trust: true,
      projectsTotal: 1,
    );

void main() {
  testWidgets('Running filter keeps only active conversations', (tester) async {
    final app = AppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'idle', title: 'Idle chat', project: 'No project'),
        SessionRow(id: 'busy', title: 'Busy chat', project: 'No project', busy: true),
      ]);
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
    )));
    expect(find.text('Idle chat'), findsOneWidget);
    expect(find.text('Busy chat'), findsOneWidget);
    await tester.tap(find.text('Running'));
    await tester.pump();
    expect(find.text('Idle chat'), findsNothing);
    expect(find.text('Busy chat'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.text('Idle chat'), findsOneWidget);
  });

  testWidgets('Waiting filter keeps conversations with pending questions', (tester) async {
    final app = AppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'idle', title: 'Idle chat', project: 'No project'),
        SessionRow(id: 'waiting', title: 'Question chat', project: 'No project', busy: true, questionCount: 2),
      ]);
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
    )));
    await tester.tap(find.text('Waiting'));
    await tester.pump();
    expect(find.text('Idle chat'), findsNothing);
    expect(find.text('Question chat'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.text('Idle chat'), findsOneWidget);
  });

  testWidgets('long press opens pin, archive and delete actions', (tester) async {
    final app = AppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'one', title: 'One chat', project: 'No project'),
      ]);
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
    )));
    await tester.longPress(find.text('One chat'));
    await tester.pumpAndSettle();
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this conversation?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this conversation?'), findsNothing);
  });

  testWidgets('Select builds a batch and archives the chosen conversations', (tester) async {
    final app = _FakeAppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'one', title: 'One chat', project: 'No project'),
        SessionRow(id: 'two', title: 'Two chat', project: 'No project'),
      ]);
    final removed = <String>[];
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
      onSessionRemoved: removed.add,
    )));
    await tester.longPress(find.text('One chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.text('Two chat'));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Archive'));
    await tester.pumpAndSettle();
    expect(app.archived, ['one', 'two']);
    expect(removed, ['one', 'two']);
    expect(find.textContaining('selected'), findsNothing);
  });

  testWidgets('Running filter drops selected sessions that became hidden', (tester) async {
    final app = _FakeAppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'idle', title: 'Idle chat', project: 'No project'),
        SessionRow(id: 'busy', title: 'Busy chat', project: 'No project', busy: true),
      ]);
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
    )));
    await tester.longPress(find.text('Idle chat'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Select'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Busy chat'));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.text('Running'));
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Archive'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(app.archived, ['busy']);
  });

  testWidgets('batch menu pins selected conversations', (tester) async {
    final app = _FakeAppState()
      ..overview = overviewWith(const [
        SessionRow(id: 'one', title: 'One chat', project: 'No project'),
      ]);
    await tester.pumpWidget(wrap(SessionDrawer(
      state: app,
      activeId: null,
      onNew: ({String? cwd, bool noProject = false}) {},
      onOpen: (_) {},
      onSearch: () {},
      onActivity: () {},
      onUsage: () {},
      onSettings: () {},
      onEngine: () {},
    )));
    await tester.longPress(find.text('One chat'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Select'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin selected'));
    await tester.pumpAndSettle();
    expect(app.pinnedCalls.single.$1, ['one']);
    expect(app.pinnedCalls.single.$2, isTrue);
  });
}
