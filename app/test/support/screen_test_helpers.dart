import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Map<String, Object?> overviewJson({
  String cwd = '/w',
  String model = 'test-model',
  List<Map<String, Object?>> projects = const [],
  List<Map<String, Object?>> sessions = const [],
  List<Map<String, Object?>> pinned = const [],
  bool ready = true,
}) =>
    {
      'version': '0.1.5',
      'cwd': cwd,
      'home': '/root',
      'model': model,
      'reasoning_effort': 'high',
      'models_scope': 'scope',
      'service': 'service',
      'connection': 'current',
      'no_project': {'path': null, 'name': 'No project', 'sessions': sessions, 'count': sessions.length},
      'projects': projects,
      'sessions': sessions,
      'pinned': pinned,
      'efforts': ['low', 'medium', 'high'],
      'ready': ready,
      'git': true,
    };

Map<String, Object?> settingsJson({
  List<Map<String, Object?>> credentials = const [],
  List<Object?> mcp = const [],
  List<Object?> skills = const [],
  String provider = 'openai',
  String model = 'test-model',
}) =>
    {
      'credentials': credentials,
      'provider': provider,
      'model': model,
      'current': 'openai',
      'ready': true,
      'home': '/root',
      'version': '0.1.5',
      'values': {},
      'signin': {},
      'mcp': mcp,
      'skills': skills,
      'paths': {},
    };

Map<String, Object?> modelsReplyJson({
  List<Map<String, Object?>> models = const [],
  String current = 'test-model',
}) =>
    {
      'models': models,
      'current': current,
      'models_scope': 'scope',
      'efforts': {'test-model': ['low', 'high']},
    };

Map<String, Object?> sessionJson({
  String id = 's1',
  String title = 'Session',
  String project = 'workspace',
  int? asked,
  int? updated,
  bool busy = false,
  bool pinned = false,
  int questionCount = 0,
}) =>
    {
      'id': id,
      'title': title,
      'project': project,
      'asked': asked ?? 1765000000,
      'updated': updated ?? 1765000000,
      'busy': busy,
      'pinned': pinned,
      'question_count': questionCount,
    };

http.Response jsonResponse(Object body, {int status = 200}) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

MockClient apiMock(Future<http.Response> Function(http.Request request) handler) => MockClient(handler);

AppState connectedApp({
  required http.Client httpClient,
  Map<String, Object?>? overview,
  Map<String, Object?>? settings,
  Map<String, Object?>? models,
}) {
  final app = AppState();
  app.client = FreehandClient(baseUrl: 'http://127.0.0.1:1', token: 't', httpClient: httpClient);
  app.overview = Overview.fromJson(overview ?? overviewJson());
  app.settings = SettingsSnapshot.fromJson(settings ?? settingsJson());
  app.models = ModelsReply.fromJson(models ?? modelsReplyJson());
  app.ready = true;
  return app;
}

Widget screenApp(AppState app, Widget child) => ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: child,
      ),
    );

void useLargeScreen(WidgetTester tester, {Size size = const Size(800, 2400)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
