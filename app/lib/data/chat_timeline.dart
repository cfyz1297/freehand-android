import 'package:collection/collection.dart';

import 'models.dart';

/// One thing in the conversation. The timeline is mutable while the model streams; the UI listens to [revision].
abstract class ChatEntry {
  ChatEntry(this.id);
  final int id;
}

class UserEntry extends ChatEntry {
  UserEntry(super.id, {required this.text, this.pictures = const [], this.queued = false, this.n, this.at});
  final String text;
  final List<String> pictures;
  final bool queued;
  final int? n;
  final DateTime? at;
}

class AssistantEntry extends ChatEntry {
  AssistantEntry(super.id, {this.text = '', this.at, this.streaming = true, this.cut = false});
  String text;
  DateTime? at;
  bool streaming;
  bool cut;
}

class ThoughtEntry extends ChatEntry {
  ThoughtEntry(super.id, {this.text = ''});
  String text;
  bool streaming = true;
}

class ToolEntry extends ChatEntry {
  ToolEntry(super.id, {required this.name, this.args = const {}, this.output = '', this.ok = true,
      this.status = '', this.running = true});
  final String name;
  final Map<String, dynamic> args;
  String output;
  bool ok;
  String status;
  bool running;
  DateTime? startedAt;
  DateTime? finishedAt;

  String get command => strOf(args['command']);
  String get description => strOf(args['description']);
}

class ShellEntry extends ChatEntry {
  ShellEntry(super.id, {required this.command, this.output = '', this.rc = 0, this.shared = true, this.running = true});
  final String command;
  String output;
  int rc;
  bool shared;
  bool running;
}

class NoteEntry extends ChatEntry {
  NoteEntry(super.id, {required this.kind, this.text = '', this.data = const {}});
  final String kind; // finish, compaction, interrupt, edit, turn_end, error, retry, refusal
  String text;
  final Map<String, dynamic> data;
}

class ChatTimeline {
  final List<ChatEntry> entries = [];
  SessionState? state;
  String title = '';
  String? suggestion;
  int lastSeq = 0;
  int revision = 0;
  int _next = 1;
  int _structure = 0;
  int _blocksAt = -1;
  List<ChatBlock>? _blocks;
  bool streaming = false;

  int _id() {
    _structure++;
    return _next++;
  }

  void reset({required List<TimelineEvent> history, SessionState? state, String title = ''}) {
    entries.clear();
    _structure++;
    this.state = state;
    this.title = title;
    lastSeq = 0;
    streaming = false;
    for (final event in history) {
      apply(event, notify: false);
    }
    revision++;
  }

  void apply(TimelineEvent event, {bool notify = true}) {
    if (event.seq != null && event.seq! > lastSeq) lastSeq = event.seq!;
    final data = event.data;
    switch (event.type) {
      case 'hello':
        final s = data['state'];
        if (s is Map) state = SessionState.fromJson(s);
        break;
      case 'state':
      case 'queue_changed':
      case 'flags':
      case 'questions_changed':
        final s = data['state'];
        if (s is Map) state = SessionState.fromJson(s);
        break;
      case 'title':
        title = strOf(data['title']);
        break;
      case 'user':
        _closeStreams();
        entries.add(UserEntry(_id(),
            text: event.text,
            pictures: asList(data['pictures']).map((e) => '$e').toList(),
            queued: boolOf(data['queued']),
            n: data['n'] == null ? null : intOf(data['n']),
            at: event.at));
        break;
      case 'assistant':
        _closeStreams();
        entries.add(AssistantEntry(_id(), text: event.text, at: event.at, streaming: false, cut: boolOf(data['cut'])));
        break;
      case 'text':
        streaming = true;
        final delta = event.delta;
        final open = _openAssistant();
        if (open != null) {
          open.text += delta;
        } else {
          entries.add(AssistantEntry(_id(), text: delta));
        }
        break;
      case 'thought':
        entries.add(ThoughtEntry(_id(), text: event.text)..streaming = false);
        break;
      case 'reasoning':
        final open = _openThought();
        if (open != null) {
          open.text += event.delta;
        } else {
          entries.add(ThoughtEntry(_id(), text: event.delta));
        }
        break;
      case 'block_end':
        _closeStreams();
        break;
      case 'tool_start':
        _closeStreams();
        entries.add(ToolEntry(_id(),
            name: event.name,
            args: asMap(data['args']),
            running: true)..startedAt = DateTime.now());
        break;
      case 'tool_output':
        final tool = _lastTool(running: true);
        if (tool != null) tool.output += event.delta;
        break;
      case 'tool_end':
        _closeStreams();
        final output = strOf(data['output']);
        final tool = _lastTool(running: true, name: event.name);
        if (tool != null) {
          tool
            ..output = output.isNotEmpty ? output : tool.output
            ..ok = event.ok
            ..status = event.status
            ..running = false
            ..finishedAt = DateTime.now();
        } else {
          entries.add(ToolEntry(_id(),
              name: event.name, output: output, ok: event.ok, status: event.status, running: false));
        }
        break;
      case 'finish':
        entries.add(NoteEntry(_id(), kind: 'finish', text: event.summary));
        break;
      case 'compaction':
      case 'compaction_failed':
        entries.add(NoteEntry(_id(), kind: 'compaction', text: strOf(data['note']), data: data));
        break;
      case 'edit':
      case 'context_edit':
        entries.add(NoteEntry(_id(), kind: 'edit', text: strOf(data['note'], strOf(data['text'])), data: data));
        break;
      case 'interrupt':
        final last = entries.isEmpty ? null : entries.last;
        if (last is AssistantEntry) last.cut = true;
        entries.add(NoteEntry(_id(), kind: 'interrupt'));
        _closeStreams();
        break;
      case 'turn_end':
        _closeStreams();
        entries.add(NoteEntry(_id(), kind: 'turn_end', data: data));
        break;
      case 'refusal':
        _closeStreams();
        entries.add(NoteEntry(_id(), kind: 'refusal'));
        break;
      case 'error':
        entries.add(NoteEntry(_id(), kind: 'error', text: strOf(data['error'], strOf(data['message']))));
        break;
      case 'retry':
        entries.add(NoteEntry(_id(), kind: 'retry', text: strOf(data['message'], strOf(data['reason']))));
        break;
      case 'shell_start':
        entries.add(ShellEntry(_id(), command: event.text.isNotEmpty ? event.text : strOf(data['command'])));
        break;
      case 'shell':
        _closeStreams();
        final shell = entries.whereType<ShellEntry>().lastOrNull;
        if (shell != null && shell.running) {
          shell
            ..output = event.text.isNotEmpty ? event.text : strOf(data['output'])
            ..rc = intOf(data['rc'])
            ..shared = boolOf(data['shared'], true)
            ..running = false;
        } else {
          entries.add(ShellEntry(_id(),
              command: event.text.isNotEmpty ? event.text : strOf(data['command']),
              output: strOf(data['output']), rc: intOf(data['rc']), shared: boolOf(data['shared'], true), running: false));
        }
        break;
      case 'suggestion':
        if (strOf(data['status']) == 'ready' || strOf(data['status']).isEmpty) {
          suggestion = strOf(data['text']);
        }
        break;
      case 'idle':
        _closeStreams();
        final s = data['state'];
        if (s is Map) state = SessionState.fromJson(s);
        break;
      case 'external':
        final s = data['state'];
        if (s is Map) state = SessionState.fromJson(s);
        final list = asList(data['history']);
        if (list.isNotEmpty) {
          reset(history: list.map((e) {
            final m = asMap(e);
            return TimelineEvent(strOf(m['type']), m, at: dateOf(m['at']));
          }).toList(), state: state, title: title);
        }
        break;
      default:
        break;
    }
    if (notify) revision++;
  }

  AssistantEntry? _openAssistant() {
    if (entries.isEmpty) return null;
    final last = entries.last;
    return last is AssistantEntry && last.streaming ? last : null;
  }

  ThoughtEntry? _openThought() {
    if (entries.isEmpty) return null;
    final last = entries.last;
    return last is ThoughtEntry && last.streaming ? last : null;
  }

  ToolEntry? _lastTool({bool? running, String? name}) {
    for (var i = entries.length - 1; i >= 0; i--) {
      final e = entries[i];
      if (e is ToolEntry && (running == null || e.running == running) && (name == null || e.name == name)) {
        return e;
      }
    }
    return null;
  }

  void _closeStreams() {
    streaming = false;
    for (final e in entries) {
      if (e is AssistantEntry) e.streaming = false;
      if (e is ThoughtEntry) e.streaming = false;
    }
  }

  bool get isEmpty => entries.isEmpty;

  List<ChatBlock> blocks() {
    final cached = _blocks;
    if (cached != null && _blocksAt == _structure) return cached;
    final out = <ChatBlock>[];
    final activity = <ChatEntry>[];
    void flush() {
      if (activity.isEmpty) return;
      out.add(ChatBlock.activity(List<ChatEntry>.of(activity)));
      activity.clear();
    }

    for (final e in entries) {
      if (e is UserEntry || e is AssistantEntry) {
        if (e is AssistantEntry && e.text.trim().isEmpty && e.streaming) {
          flush();
          out.add(ChatBlock.answer(e));
          continue;
        }
        flush();
        if (e is UserEntry) {
          out.add(ChatBlock.user(e));
        } else if (e is AssistantEntry) {
          out.add(ChatBlock.answer(e));
        }
      } else if (e is NoteEntry && (e.kind == 'turn_end' || e.kind == 'finish')) {
        if (e.kind == 'turn_end' && e.data['status'] == 'error') activity.add(e);
      } else {
        activity.add(e);
      }
    }
    flush();
    _blocks = out;
    _blocksAt = _structure;
    return out;
  }
}

class ChatBlock {
  ChatBlock._({this.user, this.answer, this.activity});
  final UserEntry? user;
  final AssistantEntry? answer;
  final List<ChatEntry>? activity;

  factory ChatBlock.user(UserEntry entry) => ChatBlock._(user: entry);
  factory ChatBlock.answer(AssistantEntry entry) => ChatBlock._(answer: entry);
  factory ChatBlock.activity(List<ChatEntry> entries) => ChatBlock._(activity: entries);

  bool get isUser => user != null;
  bool get isAnswer => answer != null;
  bool get isActivity => activity != null;
}
