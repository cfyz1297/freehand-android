import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'sse.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.code = '', this.status = 0, this.project});
  final String message;
  final String code;
  final int status;
  final String? project;

  bool get needsTrust => code == 'needs_trust';
  bool get unauthorized => status == 401 || status == 403;

  @override
  String toString() => message.isEmpty ? 'Request failed' : message;
}

class FreehandClient {
  FreehandClient({required this.baseUrl, required this.token, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String token;
  final http.Client _http;

  Uri get origin {
    final uri = Uri.parse(baseUrl);
    return Uri(scheme: uri.scheme.isEmpty ? 'http' : uri.scheme, host: uri.host, port: uri.port);
  }

  Map<String, String> get authHeaders => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };

  Uri uri(String path, [Map<String, Object?> query = const {}]) {
    final clean = path.startsWith('/') ? path : '/$path';
    final filtered = <String, String>{};
    query.forEach((key, value) {
      if (value == null) return;
      filtered[key] = value is bool ? (value ? '1' : '0') : '$value';
    });
    return origin.replace(path: clean, queryParameters: filtered.isEmpty ? null : filtered);
  }

  Future<dynamic> get(String path, {Map<String, Object?> query = const {}}) async {
    final response = await _http.get(uri(path, query), headers: authHeaders).timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<dynamic> post(String path, [Map<String, Object?> body = const {}, Map<String, Object?> query = const {}]) async {
    final response = await _http
        .post(uri(path, query),
            headers: {...authHeaders, 'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 60));
    return _decode(response);
  }

  Future<Uint8List> bytes(String path, {Map<String, Object?> query = const {}}) async {
    final response = await _http.get(uri(path, query), headers: authHeaders).timeout(const Duration(seconds: 60));
    if (response.statusCode >= 400) _decode(response);
    return response.bodyBytes;
  }

  dynamic _decode(http.Response response) {
    dynamic body;
    if (response.bodyBytes.isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        body = response.body;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return body;
    final map = body is Map ? asMap(body) : <String, dynamic>{};
    throw ApiException(
      strOf(map['error'], response.reasonPhrase ?? 'Request failed'),
      code: strOf(map['code']),
      status: response.statusCode,
      project: map['project'] as String?,
    );
  }

  Future<Map<String, dynamic>> ping() async => asMap(await get('/api/ping'));

  Future<Overview> overview({String? cwd, int projects = 40, List<String>? every, bool allNoProject = false}) async {
    final data = await get('/api/state', query: {
      'cwd': cwd,
      'projects': projects,
      'all': every?.join('\n'),
      'all_no_project': allNoProject ? 1 : null,
    });
    return Overview.fromJson(data);
  }

  Future<SettingsSnapshot> settings({String? cwd}) async =>
      SettingsSnapshot.fromJson(await get('/api/settings', query: {'cwd': cwd}));

  Future<ModelsReply> models({String? cwd, String? connection}) async =>
      ModelsReply.fromJson(await get('/api/models', query: {'cwd': cwd, 'connection': connection}));

  Future<List<SlashCommand>> commands({String? cwd, String? session}) async {
    final data = await get('/api/commands', query: {'cwd': cwd, 'session': session});
    return asList(asMap(data)['commands']).map(SlashCommand.fromJson).toList();
  }

  Future<({List<SearchHit> hits, List<ProjectGroup> projects})> search(String q, {String? cwd}) async {
    final data = asMap(await get('/api/search', query: {'q': q, 'cwd': cwd}));
    return (
      hits: asList(data['hits']).map(SearchHit.fromJson).toList(),
      projects: asList(data['projects']).map(ProjectGroup.fromJson).toList(),
    );
  }

  Future<List<SessionRow>> archived({String? project, bool noProject = false}) async {
    final data = asMap(await get('/api/archived', query: {'path': project, 'no_project': noProject ? 1 : null}));
    return asList(data['hits']).map(SessionRow.fromJson).toList();
  }

  Future<List<String>> files({String? cwd, String q = ''}) async {
    final data = asMap(await get('/api/files', query: {'cwd': cwd, 'q': q}));
    return asList(data['files']).map((e) => '$e').toList();
  }

  Future<String?> project(String path, {bool remove = false}) async {
    final data = asMap(await post('/api/projects', {'path': path, 'remove': remove}));
    return data['path'] as String?;
  }

  Future<void> trust(String path) async => post('/api/trust', {'cwd': path, 'trusted': true});

  Future<String> createSession({String? cwd, bool noProject = false, String? worktree}) async {
    final data = asMap(await post('/api/sessions', {'cwd': cwd, 'no_project': noProject, 'worktree': worktree}));
    return strOf(data['id']);
  }

  Future<SessionDetail> session(String id) async => SessionDetail.fromJson(await get('/api/sessions/$id'));

  Future<void> sendMessage(String id, String text, {String mode = 'steer', List<Map<String, String>> images = const [], List<String> pictures = const []}) async {
    await post('/api/sessions/$id/message', {
      'text': text,
      'mode': mode,
      'images': images,
      'pictures': pictures,
    });
  }

  Future<void> shell(String id, String command, {bool share = true}) async =>
      post('/api/sessions/$id/shell', {'command': command, 'share': share});

  Future<void> interrupt(String id) async => post('/api/sessions/$id/interrupt');

  Future<void> resume(String id, int turn) async => post('/api/sessions/$id/resume', {'turn': turn});

  Future<void> answerQuestion(String id, String requestId, List<String>? answers) async =>
      post('/api/sessions/$id/answer', {'id': requestId, 'answers': answers});

  Future<void> reportQuestionDrafts(String id, String check, List<String> ids) async =>
      post('/api/sessions/$id/question-draft', {'check': check, 'ids': ids});

  Future<SessionState> unqueue(String id, {String text = '', String queueId = ''}) async {
    final data = asMap(await post('/api/sessions/$id/unqueue', {'text': text, 'queue_id': queueId}));
    return SessionState.fromJson(data['state']);
  }

  Future<SessionState> configure(String id, String key, Object? value, {String? connection}) async {
    final body = <String, Object?>{'key': key, 'value': value};
    if (connection != null) body['connection'] = connection;
    final data = asMap(await post('/api/sessions/$id/config', body));
    return SessionState.fromJson(data['state']);
  }

  Future<void> rename(String id, String title) async => post('/api/sessions/$id/title', {'title': title});

  Future<void> flag(String id, String name, bool on) async => post('/api/sessions/$id/flag', {'name': name, 'on': on});

  Future<String> branch(String id, int n) async {
    final data = asMap(await post('/api/sessions/$id/branch', {'n': n}));
    return strOf(data['id']);
  }

  Future<Map<String, dynamic>> rewind(String id, int n, {String what = 'both', bool force = false}) async =>
      asMap(await post('/api/sessions/$id/rewind', {'n': n, 'what': what, 'force': force}));

  Future<void> deleteSession(String id) async => post('/api/sessions/$id/delete');

  Future<Changes> changes(String id, {String? commit, String? to}) async =>
      Changes.fromJson(await get('/api/sessions/$id/changes', query: {'commit': commit, 'to': to}));

  Future<Map<String, dynamic>> context(String id) async => asMap(await get('/api/sessions/$id/context'));

  Future<Map<String, dynamic>> undo(String id) async => asMap(await post('/api/sessions/$id/undo'));

  Future<Map<String, dynamic>> putBack(String id) async => asMap(await post('/api/sessions/$id/put-back'));

  Future<Map<String, dynamic>> revertFiles(String id, List<String> paths) async =>
      asMap(await post('/api/sessions/$id/revert-files', {'paths': paths}));

  Future<Map<String, dynamic>> rewindPreview(String id, int n) async =>
      asMap(await get('/api/sessions/$id/rewind-preview', query: {'n': n}));

  Future<String> exportMarkdown(String id) async {
    final data = await bytes('/api/sessions/$id/export', query: {'format': 'md'});
    return utf8.decode(data);
  }

  Future<String> exportHtml(String id) async {
    final data = await bytes('/api/sessions/$id/export', query: {'format': 'html'});
    return utf8.decode(data);
  }

  Future<String> settingsSave(String key, Object? value) async {
    final data = asMap(await post('/api/settings', {'key': key, 'value': value}));
    return strOf(data['model']);
  }

  Future<void> login(String service, {String? key, bool makeDefault = false}) async {
    await post('/api/login', {'service': service, 'key': key, 'default': makeDefault});
  }

  Future<void> logout(String service) async => post('/api/logout', {'service': service});

  Future<void> useProvider(String service) async => post('/api/provider', {'service': service});

  Future<Map<String, dynamic>> mcpAdd({required String name, String? commandLine, String? pairsLine, List<String>? argv, Map<String, String>? pairs, String? url}) async =>
      asMap(await post('/api/mcp', {'name': name, 'command_line': commandLine, 'pairs_line': pairsLine, 'argv': argv, 'pairs': pairs, 'url': url}));

  Future<void> mcpRemove(String name) async => post('/api/mcp', {'name': name, 'remove': true});

  Future<List<Map<String, dynamic>>> mcpTools(String name) async {
    final data = asMap(await get('/api/mcp/${Uri.encodeComponent(name)}/tools'));
    return asList(data['tools']).map(asMap).toList();
  }

  // Workbench -----------------------------------------------------------------
  Future<FileList> workbenchFiles(String session, {String? path}) async =>
      FileList.fromJson(await get('/api/workbench/files', query: {'session': session, 'path': path}));

  Future<GitStatus> git(String session) async =>
      GitStatus.fromJson(await get('/api/workbench/git', query: {'session': session}));

  Future<Map<String, dynamic>> gitAction(String session, String action, {List<String> paths = const [], String? message, String? branch, bool confirm = false, Map<String, Object?> extra = const {}}) async =>
      asMap(await post('/api/workbench/git', {
        'session': session,
        'action': action,
        'paths': paths,
        'message': message,
        'branch': branch,
        'confirm': confirm,
        ...extra,
      }));

  Future<Map<String, dynamic>> workbenchAction(String action, Map<String, Object?> data) async {
    final body = <String, Object?>{'action': action, ...data};
    final result = await post('/api/workbench/$action', body);
    return asMap(result);
  }

  Future<Map<String, dynamic>> workbenchGet(String name, {Map<String, Object?> query = const {}}) async =>
      asMap(await get('/api/workbench/$name', query: query));

  Future<List<TerminalSession>> terminals(String session, {int after = 0}) async {
    final data = asMap(await get('/api/workbench/terminals', query: {'session': session, 'after': after}));
    return asList(data['items']).map(TerminalSession.fromJson).toList();
  }

  Future<TerminalSession> startTerminal(String session, {String? command, String? name}) async =>
      TerminalSession.fromJson(await post('/api/workbench/terminal', {
        'session': session,
        'action': 'start',
        'command': command,
        'name': name,
      }));

  Future<void> terminalInput(String session, String id, String text) async => post('/api/workbench/terminal', {
        'session': session,
        'action': 'input',
        'id': id,
        'text': text,
      });

  Future<void> terminalResize(String session, String id, int rows, int cols) async => post('/api/workbench/terminal', {
        'session': session,
        'action': 'resize',
        'id': id,
        'rows': rows,
        'cols': cols,
      });

  Future<void> terminalClose(String session, String id) async =>
      post('/api/workbench/terminal', {'session': session, 'action': 'close', 'id': id});

  Future<Map<String, dynamic>> filePreview(String session, String path) async =>
      asMap(await get('/api/sessions/$session/file-preview', query: {'path': path}));

  Future<Uint8List> fileBytes(String session, String path) async =>
      bytes('/api/sessions/$session/file', query: {'path': path});

  Future<Uint8List> downloadBytes(String session, String path) async =>
      bytes('/api/sessions/$session/download', query: {'path': path});

  Future<Uint8List> imageBytes(String session, String name) async =>
      bytes('/api/sessions/$session/images/${Uri.encodeComponent(name)}');

  // Events --------------------------------------------------------------------
  Stream<TimelineEvent> events(String session, {int? after}) async* {
    final request = http.Request('GET', uri('/api/sessions/$session/events', {'after': after}))
      ..headers.addAll({...authHeaders, 'Accept': 'text/event-stream', 'Cache-Control': 'no-store'});
    final response = await _http.send(request);
    if (response.statusCode != 200) {
      final text = await response.stream.bytesToString();
      String message = response.reasonPhrase ?? 'The event stream failed';
      String code = '';
      try {
        final map = asMap(jsonDecode(text));
        message = strOf(map['error'], message);
        code = strOf(map['code']);
      } catch (_) {}
      throw ApiException(message, status: response.statusCode, code: code);
    }
    final parser = SseParser();
    await for (final line in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      final message = parser.addLine(line);
      if (message == null) continue;
      try {
        yield TimelineEvent.fromSse(message.event, message.data, seq: int.tryParse(message.id ?? ''));
      } on FormatException {
        continue;
      }
    }
  }

  void close() => _http.close();
}
