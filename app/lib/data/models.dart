import 'dart:convert';

Map<String, dynamic> asMap(Object? value) =>
    value is Map<String, dynamic> ? value : value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<dynamic> asList(Object? value) => value is List ? value : const [];

String strOf(Object? value, [String fallback = '']) => value is String ? value : value == null ? fallback : '$value';

int intOf(Object? value, [int fallback = 0]) =>
    value is int ? value : value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

double doubleOf(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;

bool boolOf(Object? value, [bool fallback = false]) =>
    value is bool ? value : value == null ? fallback : '$value' == 'true' || value == 1;

DateTime? dateOf(Object? value) {
  if (value == null) return null;
  if (value is num) return DateTime.fromMillisecondsSinceEpoch((value * 1000).round());
  return DateTime.tryParse('$value');
}

class RuntimeStatus {
  const RuntimeStatus({
    required this.phase,
    this.progress = 0,
    this.message = '',
    this.url,
    this.token,
    this.version,
    this.error,
    this.installed = false,
  });

  final String phase;
  final double progress;
  final String message;
  final String? url;
  final String? token;
  final String? version;
  final String? error;
  final bool installed;

  static const idle = RuntimeStatus(phase: 'notInstalled');

  bool get busy => phase == 'installing' || phase == 'starting' || phase == 'stopping';
  bool get running => phase == 'running' && url != null && token != null;
  bool get failed => phase == 'error';

  factory RuntimeStatus.fromJson(Object? value) {
    final map = asMap(value);
    return RuntimeStatus(
      phase: strOf(map['phase'], 'notInstalled'),
      progress: doubleOf(map['progress']),
      message: strOf(map['message']),
      url: (map['url'] as String?)?.isNotEmpty == true ? map['url'] as String : null,
      token: (map['token'] as String?)?.isNotEmpty == true ? map['token'] as String : null,
      version: map['version'] as String?,
      error: map['error'] as String?,
      installed: boolOf(map['installed']),
    );
  }

  RuntimeStatus copyWith({
    String? phase,
    double? progress,
    String? message,
    String? url,
    String? token,
    String? version,
    String? error,
    bool? installed,
  }) =>
      RuntimeStatus(
        phase: phase ?? this.phase,
        progress: progress ?? this.progress,
        message: message ?? this.message,
        url: url ?? this.url,
        token: token ?? this.token,
        version: version ?? this.version,
        error: error ?? this.error,
        installed: installed ?? this.installed,
      );
}

class Credential {
  const Credential({
    required this.id,
    required this.label,
    required this.present,
    this.source = '',
    this.detail = '',
    this.provider = '',
    this.primary = false,
  });

  final String id;
  final String label;
  final bool present;
  final String source;
  final String detail;
  final String provider;
  final bool primary;

  factory Credential.fromJson(Object? value) {
    final map = asMap(value);
    return Credential(
      id: strOf(map['id']),
      label: strOf(map['label'], strOf(map['name'])),
      present: boolOf(map['present']),
      source: strOf(map['source']),
      detail: strOf(map['detail']),
      provider: strOf(map['provider']),
      primary: boolOf(map['primary']),
    );
  }
}

class SettingsSnapshot {
  const SettingsSnapshot({
    required this.credentials,
    required this.provider,
    required this.model,
    required this.current,
    required this.ready,
    required this.home,
    required this.version,
    required this.values,
    required this.signin,
    required this.mcp,
    required this.skills,
    required this.paths,
  });

  final List<Credential> credentials;
  final String provider;
  final String model;
  final String current;
  final bool ready;
  final String home;
  final String version;
  final Map<String, dynamic> values;
  final Map<String, dynamic> signin;
  final List<dynamic> mcp;
  final List<dynamic> skills;
  final Map<String, dynamic> paths;

  factory SettingsSnapshot.fromJson(Object? value) {
    final map = asMap(value);
    return SettingsSnapshot(
      credentials: asList(map['credentials']).map(Credential.fromJson).toList(),
      provider: strOf(map['provider']),
      model: strOf(map['model']),
      current: strOf(map['current']),
      ready: boolOf(map['ready']),
      home: strOf(map['home']),
      version: strOf(map['version']),
      values: asMap(map['values']),
      signin: asMap(map['signin']),
      mcp: asList(map['mcp']),
      skills: asList(map['skills']),
      paths: asMap(map['paths']),
    );
  }
}

class SessionRow {
  const SessionRow({
    required this.id,
    required this.title,
    required this.project,
    this.updated,
    this.asked,
    this.branch = '',
    this.calls = 0,
    this.busy = false,
    this.pinned = false,
    this.archived = false,
    this.line = '',
    this.questionCount = 0,
  });

  final String id;
  final String title;
  final String project;
  final DateTime? updated;
  final DateTime? asked;
  final String branch;
  final int calls;
  final bool busy;
  final bool pinned;
  final bool archived;
  final String line;
  final int questionCount;

  String get displayTitle => title.trim().isEmpty ? 'New conversation' : title.trim();

  factory SessionRow.fromJson(Object? value) {
    final map = asMap(value);
    return SessionRow(
      id: strOf(map['id']),
      title: strOf(map['title']),
      project: strOf(map['project'], 'No project'),
      updated: dateOf(map['updated']),
      asked: dateOf(map['asked']),
      branch: strOf(map['branch']),
      calls: intOf(map['calls']),
      busy: boolOf(map['busy']),
      pinned: boolOf(map['pinned']),
      archived: boolOf(map['archived']),
      line: strOf(map['line']),
      questionCount: intOf(map['question_count']),
    );
  }

  SessionRow copyWith({String? title, bool? pinned, bool? archived, bool? busy}) => SessionRow(
        id: id,
        title: title ?? this.title,
        project: project,
        updated: updated,
        asked: asked,
        branch: branch,
        calls: calls,
        busy: busy ?? this.busy,
        pinned: pinned ?? this.pinned,
        archived: archived ?? this.archived,
        line: line,
        questionCount: questionCount,
      );
}

class ProjectGroup {
  const ProjectGroup({
    required this.path,
    required this.name,
    required this.sessions,
    this.missing = false,
    this.count = 0,
    this.archived = 0,
  });

  final String? path;
  final String name;
  final List<SessionRow> sessions;
  final bool missing;
  final int count;
  final int archived;

  factory ProjectGroup.fromJson(Object? value) {
    final map = asMap(value);
    final path = map['path'];
    return ProjectGroup(
      path: path is String && path.isNotEmpty ? path : null,
      name: strOf(map['name'], 'No project'),
      sessions: asList(map['sessions']).map(SessionRow.fromJson).toList(),
      missing: boolOf(map['missing']),
      count: intOf(map['count'], asList(map['sessions']).length),
      archived: intOf(map['archived']),
    );
  }
}

class Overview {
  const Overview({
    required this.version,
    required this.cwd,
    required this.home,
    required this.model,
    required this.reasoningEffort,
    required this.modelsScope,
    required this.service,
    required this.connection,
    required this.projects,
    required this.noProject,
    required this.sessions,
    required this.pinned,
    required this.efforts,
    required this.ready,
    required this.git,
    required this.theme,
    required this.trust,
    required this.projectsTotal,
  });

  final String version;
  final String? cwd;
  final String home;
  final String model;
  final String reasoningEffort;
  final String modelsScope;
  final String service;
  final String connection;
  final List<ProjectGroup> projects;
  final ProjectGroup noProject;
  final List<SessionRow> sessions;
  final List<SessionRow> pinned;
  final List<String> efforts;
  final bool ready;
  final bool git;
  final String theme;
  final bool? trust;
  final int projectsTotal;

  List<ProjectGroup> get groups => [noProject, ...projects];

  factory Overview.fromJson(Object? value) {
    final map = asMap(value);
    final noProject = asMap(map['no_project']);
    return Overview(
      version: strOf(map['version']),
      cwd: map['cwd'] as String?,
      home: strOf(map['home']),
      model: strOf(map['model']),
      reasoningEffort: strOf(map['reasoning_effort']),
      modelsScope: strOf(map['models_scope']),
      service: strOf(map['service']),
      connection: strOf(map['connection'], 'current'),
      projects: asList(map['projects']).map(ProjectGroup.fromJson).toList(),
      noProject: ProjectGroup.fromJson({'path': null, ...noProject}),
      sessions: asList(map['sessions']).map(SessionRow.fromJson).toList(),
      pinned: asList(map['pinned']).map(SessionRow.fromJson).toList(),
      efforts: asList(map['efforts']).map((e) => '$e').toList(),
      ready: boolOf(map['ready']),
      git: boolOf(map['git']),
      theme: strOf(map['theme'], 'dark'),
      trust: map['trust'] is bool ? map['trust'] as bool : null,
      projectsTotal: intOf(map['projects_total'], asList(map['projects']).length),
    );
  }

  List<SessionRow> get allSessions {
    final seen = <String>{};
    final all = <SessionRow>[];
    for (final s in [...pinned, ...noProject.sessions, ...projects.expand((p) => p.sessions)]) {
      if (seen.add(s.id)) all.add(s);
    }
    return all;
  }
}

class AgentQuestion {
  const AgentQuestion({required this.title, this.options = const []});
  final String title;
  final List<String> options;

  factory AgentQuestion.fromJson(Object? value) {
    final map = asMap(value);
    return AgentQuestion(
      title: strOf(map['title']),
      options: asList(map['options']).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
    );
  }
}

class QuestionRequest {
  const QuestionRequest({required this.id, required this.questions, this.wait = false});
  final String id;
  final List<AgentQuestion> questions;
  final bool wait;

  factory QuestionRequest.fromJson(Object? value) {
    final map = asMap(value);
    return QuestionRequest(
      id: strOf(map['id']),
      wait: boolOf(map['wait']),
      questions: asList(map['questions']).map(AgentQuestion.fromJson).where((q) => q.title.isNotEmpty).toList(),
    );
  }
}

class SessionState {
  const SessionState({
    required this.id,
    required this.title,
    required this.cwd,
    this.project,
    this.busy = false,
    this.stopping = false,
    this.model = '',
    this.effort = '',
    this.efforts = const [],
    this.provider = '',
    this.modelsScope = '',
    this.service = '',
    this.account = '',
    this.contextTokens = 0,
    this.contextWindow,
    this.cost = '',
    this.modelCalls = 0,
    this.commands = 0,
    this.items = 0,
    this.pinned = false,
    this.archived = false,
    this.steer = false,
    this.undoOff,
    this.queued = const [],
    this.queuedMessages = const [],
    this.pending = const {},
    this.retry,
    this.transportNotice,
    this.suggestionTurn,
    this.elsewhere = false,
    this.since,
    this.questions = const [],
    this.connection = 'current',
  });

  final String id;
  final String title;
  final String cwd;
  final String? project;
  final bool busy;
  final bool stopping;
  final String model;
  final String effort;
  final List<String> efforts;
  final String provider;
  final String modelsScope;
  final String service;
  final String account;
  final int contextTokens;
  final int? contextWindow;
  final String cost;
  final int modelCalls;
  final int commands;
  final int items;
  final bool pinned;
  final bool archived;
  final bool steer;
  final bool? undoOff;
  final List<String> queued;
  final List<Map<String, dynamic>> queuedMessages;
  final Map<String, dynamic> pending;
  final Map<String, dynamic>? retry;
  final String? transportNotice;
  final String? suggestionTurn;
  final bool elsewhere;
  final DateTime? since;
  final List<QuestionRequest> questions;
  final String connection;

  factory SessionState.fromJson(Object? value) {
    final map = asMap(value);
    return SessionState(
      id: strOf(map['id']),
      title: strOf(map['title']),
      cwd: strOf(map['cwd']),
      project: map['project'] as String?,
      busy: boolOf(map['busy']),
      stopping: boolOf(map['stopping']),
      model: strOf(map['model']),
      effort: strOf(map['reasoning_effort']),
      efforts: asList(map['efforts']).map((e) => '$e').toList(),
      provider: strOf(map['provider']),
      modelsScope: strOf(map['models_scope']),
      service: strOf(map['service']),
      account: strOf(map['account']),
      contextTokens: intOf(map['context_tokens']),
      contextWindow: map['context_window'] == null ? null : intOf(map['context_window']),
      cost: strOf(map['cost']),
      modelCalls: intOf(map['model_calls']),
      commands: intOf(map['commands']),
      items: intOf(map['items']),
      pinned: boolOf(map['pinned']),
      archived: boolOf(map['archived']),
      steer: boolOf(map['steer']),
      undoOff: map['undo_off'] is bool ? map['undo_off'] as bool : null,
      queued: asList(map['queued']).map((e) => '$e').toList(),
      queuedMessages: asList(map['queued_messages']).map(asMap).toList(),
      pending: asMap(map['pending']),
      retry: map['retry'] is Map ? asMap(map['retry']) : null,
      transportNotice: map['transport_notice'] as String?,
      suggestionTurn: map['suggestion_turn'] as String?,
      elsewhere: boolOf(map['elsewhere']),
      since: dateOf(map['since']),
      questions: asList(map['questions'])
          .map(QuestionRequest.fromJson)
          .where((r) => r.id.isNotEmpty && r.questions.isNotEmpty)
          .toList(),
      connection: strOf(map['connection'], 'current'),
    );
  }

  String get displayTitle => title.trim().isEmpty ? 'New conversation' : title.trim();
  bool get ready => account.isNotEmpty && !account.toLowerCase().startsWith('not signed in');
}

class TimelineEvent {
  TimelineEvent(this.type, this.data, {this.seq, this.at});

  final String type;
  final Map<String, dynamic> data;
  final int? seq;
  final DateTime? at;

  String get text => strOf(data['text']);
  String get delta => strOf(data['delta']);
  String get name => strOf(data['name']);
  String get summary => strOf(data['summary']);
  String get status => strOf(data['status']);
  bool get ok => boolOf(data['ok'], true);

  factory TimelineEvent.fromSse(String? event, String json, {int? seq}) {
    final decoded = jsonDecode(json);
    final map = asMap(decoded);
    return TimelineEvent(strOf(map['type'], event ?? 'message'), map, seq: seq, at: dateOf(map['at']));
  }
}

class SessionDetail {
  const SessionDetail({required this.state, required this.history});
  final SessionState state;
  final List<TimelineEvent> history;

  factory SessionDetail.fromJson(Object? value) {
    final map = asMap(value);
    return SessionDetail(
      state: SessionState.fromJson(map['state']),
      history: asList(map['history']).map((e) {
        final m = asMap(e);
        return TimelineEvent(strOf(m['type']), m, at: dateOf(m['at']));
      }).toList(),
    );
  }
}

class ModelInfo {
  const ModelInfo({required this.id, required this.label, this.description = '', this.efforts = const []});
  final String id;
  final String label;
  final String description;
  final List<String> efforts;

  factory ModelInfo.fromJson(Object? value) {
    if (value is String) {
      final id = value.trim();
      return ModelInfo(id: id, label: id);
    }
    final map = asMap(value);
    final id = strOf(map['id'], strOf(map['name'])).trim();
    final label = strOf(map['label'], strOf(map['name'], id)).trim();
    return ModelInfo(
      id: id,
      label: label.isEmpty ? id : label,
      description: strOf(map['description']),
      efforts: asList(map['efforts']).map((e) => '$e').toList(),
    );
  }
}

class ModelsReply {
  const ModelsReply({required this.models, required this.current, required this.modelsScope, required this.efforts});
  final List<ModelInfo> models;
  final String current;
  final String modelsScope;
  final Map<String, List<String>> efforts;

  factory ModelsReply.fromJson(Object? value) {
    final map = asMap(value);
    final efforts = <String, List<String>>{};
    asMap(map['efforts']).forEach((k, v) => efforts[k] = asList(v).map((e) => '$e').toList());
    return ModelsReply(
      models: asList(map['models']).map(ModelInfo.fromJson).where((m) => m.id.isNotEmpty).toList(),
      current: strOf(map['current']),
      modelsScope: strOf(map['models_scope']),
      efforts: efforts,
    );
  }
}

class SlashCommand {
  const SlashCommand({required this.name, required this.description, this.kind = ''});
  final String name;
  final String description;
  final String kind;

  factory SlashCommand.fromJson(Object? value) {
    final map = asMap(value);
    return SlashCommand(name: strOf(map['name']), description: strOf(map['description']), kind: strOf(map['kind']));
  }
}

class FileEntry {
  const FileEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    this.bytes = 0,
    this.modified,
    this.symlink = false,
  });

  final String name;
  final String path;
  final bool isDirectory;
  final int bytes;
  final DateTime? modified;
  final bool symlink;

  factory FileEntry.fromJson(Object? value) {
    final map = asMap(value);
    return FileEntry(
      name: strOf(map['name']),
      path: strOf(map['path']),
      isDirectory: boolOf(map['directory']),
      bytes: intOf(map['bytes']),
      modified: dateOf(map['modified']),
      symlink: boolOf(map['symlink']),
    );
  }
}

class FileList {
  const FileList({required this.root, required this.folder, required this.items, this.cut = false});
  final String root;
  final String folder;
  final List<FileEntry> items;
  final bool cut;

  factory FileList.fromJson(Object? value) {
    final map = asMap(value);
    return FileList(
      root: strOf(map['root']),
      folder: strOf(map['folder']),
      items: asList(map['items']).map(FileEntry.fromJson).toList(),
      cut: boolOf(map['cut']),
    );
  }
}

class GitFile {
  const GitFile({required this.path, required this.status, this.index = '', this.worktree = '', this.staged = false});
  final String path;
  final String status;
  final String index;
  final String worktree;
  final bool staged;

  String get code => status.isNotEmpty ? status : '$index$worktree';

  factory GitFile.fromJson(Object? value) {
    final map = asMap(value);
    final index = strOf(map['index']);
    final worktree = strOf(map['worktree']);
    return GitFile(
      path: strOf(map['path']),
      status: strOf(map['status'], strOf(map['code'])),
      index: index,
      worktree: worktree,
      // git status --porcelain: a non-space index column means the change is staged.
      staged: boolOf(map['staged']) || (index.isNotEmpty && index != ' ' && index != '?'),
    );
  }
}

class GitStatus {
  const GitStatus({
    required this.root,
    required this.branch,
    required this.branches,
    required this.files,
    this.log = '',
    this.upstream = '',
    this.ahead = 0,
    this.behind = 0,
    this.remotes = const [],
    this.worktrees = const [],
    this.stashes = const [],
  });

  final String root;
  final String branch;
  final List<String> branches;
  final List<GitFile> files;
  final String log;
  final String upstream;
  final int ahead;
  final int behind;
  final List<dynamic> remotes;
  final List<dynamic> worktrees;
  final List<dynamic> stashes;

  bool get clean => files.isEmpty;

  factory GitStatus.fromJson(Object? value) {
    final map = asMap(value);
    return GitStatus(
      root: strOf(map['root']),
      branch: strOf(map['branch']),
      branches: asList(map['branches']).map((e) => '$e').toList(),
      files: asList(map['files']).map(GitFile.fromJson).toList(),
      log: strOf(map['log']),
      upstream: strOf(map['upstream']),
      ahead: intOf(map['ahead']),
      behind: intOf(map['behind']),
      remotes: asList(map['remotes']),
      worktrees: asList(map['worktrees']),
      stashes: asList(map['stashes']),
    );
  }
}

class Changes {
  const Changes({required this.files, required this.patch, this.label = ''});
  final List<GitFile> files;
  final String patch;
  final String label;

  factory Changes.fromJson(Object? value) {
    final map = asMap(value);
    return Changes(
      files: asList(map['files']).map(GitFile.fromJson).toList(),
      patch: strOf(map['patch']),
      label: strOf(map['label']),
    );
  }
}

class TerminalSession {
  const TerminalSession({
    required this.id,
    required this.cwd,
    required this.owner,
    this.name = '',
    this.output = '',
    this.reset = false,
    this.cursor = 0,
    this.exit,
  });

  final String id;
  final String cwd;
  final String owner;
  final String name;
  final String output;
  final bool reset;
  final int cursor;
  final int? exit;

  bool get alive => exit == null;

  factory TerminalSession.fromJson(Object? value) {
    final map = asMap(value);
    return TerminalSession(
      id: strOf(map['id']),
      cwd: strOf(map['cwd']),
      owner: strOf(map['owner']),
      name: strOf(map['name']),
      output: strOf(map['output']),
      reset: boolOf(map['reset']),
      cursor: intOf(map['cursor']),
      exit: map['exit'] == null ? null : intOf(map['exit']),
    );
  }
}

class SearchHit {
  const SearchHit({required this.session, this.line = ''});
  final SessionRow session;
  final String line;

  factory SearchHit.fromJson(Object? value) {
    final map = asMap(value);
    return SearchHit(session: SessionRow.fromJson(map), line: strOf(map['line']));
  }
}
