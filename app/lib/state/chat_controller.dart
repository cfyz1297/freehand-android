import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../data/api_client.dart';
import '../data/chat_timeline.dart';
import '../data/models.dart';

/// Carries the rewind-removed message back to the composer when resend/refresh fails.
class DraftRecovery implements Exception {
  const DraftRecovery({required this.text, required this.pictures, required this.cause});
  final String text;
  final List<String> pictures;
  final Object cause;

  @override
  String toString() => '$cause';
}

class ChatController extends ChangeNotifier {
  ChatController({
    required this.api,
    required this.session,
    this.cwd,
    this.onTitle,
    this.onRefreshList,
    this.onFinished,
    this.onFailed,
  });

  final FreehandClient api;
  final String? cwd;
  final void Function(String title)? onTitle;
  final Future<void> Function()? onRefreshList;
  final void Function(String title)? onFinished;
  final void Function(String message)? onFailed;

  SessionRow session;
  SessionState? state;
  final ChatTimeline timeline = ChatTimeline();
  bool loading = true;
  bool connected = false;
  String? error;
  int retryCount = 0;
  StreamSubscription<TimelineEvent>? _subscription;
  Timer? _reconnect;
  bool _closed = false;
  final Set<String> _questionDrafts = {};

  String get id => session.id;
  bool get busy => state?.busy ?? (timeline.state?.busy ?? false);
  bool get hasMessages => timeline.entries.isNotEmpty;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final detail = await api.session(id);
      if (_closed) return;
      state = detail.state;
      session = SessionRow(
        id: detail.state.id,
        title: detail.state.title,
        project: detail.state.project ?? session.project,
        busy: detail.state.busy,
        pinned: detail.state.pinned,
        archived: detail.state.archived,
        branch: session.branch,
      );
      timeline.reset(history: detail.history, state: detail.state, title: detail.state.title);
      error = null;
      loading = false;
      notifyListeners();
      _listen();
    } on ApiException catch (e) {
      if (_closed) return;
      error = e.message;
      loading = false;
      notifyListeners();
      _scheduleReconnect();
    } catch (e) {
      if (_closed) return;
      error = '$e';
      loading = false;
      notifyListeners();
    }
  }

  void _listen([int? after]) {
    _subscription?.cancel();
    connected = false;
    _subscription = api.events(id, after: after ?? (timeline.lastSeq > 0 ? timeline.lastSeq : null)).listen(
      (event) {
        if (_closed) return;
        connected = true;
        retryCount = 0;
        timeline.apply(event);
        state = timeline.state ?? state;
        if (state != null) {
          _questionDrafts.retainWhere((id) => state!.questions.any((q) => q.id == id));
        }
        if (event.type == 'question_drafts') {
          final check = strOf(event.data['check']);
          if (check.isNotEmpty) unawaited(_reportDrafts(check));
        }
        if (event.type == 'title') {
          session = session.copyWith(title: timeline.title);
          onTitle?.call(timeline.title);
        }
        if (event.type == 'turn_end' || event.type == 'idle' || event.type == 'questions_changed') {
          unawaited(onRefreshList?.call() ?? Future.value());
        }
        if (event.type == 'turn_end') {
          onFinished?.call(timeline.title);
        }
        if (event.type == 'error') {
          onFailed?.call(strOf(event.data['error'], strOf(event.data['message'])));
        }
        notifyListeners();
      },
      onError: (Object e) {
        if (_closed) return;
        connected = false;
        error = e is ApiException ? e.message : 'The event stream stopped';
        notifyListeners();
        _scheduleReconnect();
      },
      onDone: () {
        if (_closed) return;
        connected = false;
        notifyListeners();
        if (!_closed) _scheduleReconnect();
      },
      cancelOnError: true,
    );
  }

  void _scheduleReconnect() {
    _reconnect?.cancel();
    retryCount++;
    final delay = Duration(milliseconds: (400 * (1 << retryCount.clamp(0, 5))).clamp(400, 12000));
    _reconnect = Timer(delay, () async {
      if (_closed) return;
      try {
        final detail = await api.session(id);
        if (_closed) return;
        state = detail.state;
        if (timeline.isEmpty) {
          timeline.reset(history: detail.history, state: detail.state, title: detail.state.title);
        } else {
          timeline.state = detail.state;
        }
        notifyListeners();
        _listen();
      } catch (_) {
        if (!_closed) _scheduleReconnect();
      }
    });
  }

  Future<void> send(String text, {String mode = 'steer', List<Map<String, String>> images = const [], List<String> pictures = const []}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && images.isEmpty) return;
    error = null;
    timeline.suggestion = null;
    notifyListeners();
    try {
      if (mode == 'interrupt') {
        await api.interrupt(id);
        await api.sendMessage(id, trimmed, mode: 'steer', images: images, pictures: pictures);
      } else {
        await api.sendMessage(id, trimmed, mode: mode, images: images, pictures: pictures);
      }
      if (busy) {
        // The server echoes the user event; nothing optimistic is needed.
      }
    } on ApiException catch (e) {
      if (_closed) return;
      error = e.message;
      notifyListeners();
      rethrow;
    }
  }

  Future<String?> editLast() async {
    if (busy) return null;
    final user = timeline.entries.whereType<UserEntry>().where((e) => e.n != null).lastOrNull;
    if (user == null || user.n == null) return null;
    var rewound = false;
    try {
      await api.rewind(id, user.n!, what: 'conversation');
      rewound = true;
      await refresh();
    } catch (e) {
      if (!rewound) rethrow;
      throw DraftRecovery(text: user.text, pictures: user.pictures, cause: e);
    }
    return user.text;
  }

  Future<void> regenerate() async {
    if (busy) return;
    final user = timeline.entries.whereType<UserEntry>().where((e) => e.n != null).lastOrNull;
    if (user == null) return;
    var rewound = false;
    try {
      await api.rewind(id, user.n!, what: 'conversation');
      rewound = true;
      await refresh();
      await send(user.text, mode: 'steer', pictures: user.pictures);
    } catch (e) {
      if (!rewound) rethrow;
      throw DraftRecovery(text: user.text, pictures: user.pictures, cause: e);
    }
  }

  /// Retries a failed turn the way Freehand's web UI does: rewind to before the
  /// last message and send it again, keeping the message's stored pictures.
  Future<void> retryLast() async {
    if (busy) return;
    final failedTurn = _lastFailedTurn();
    if (failedTurn != null) {
      try {
        await api.resume(id, failedTurn);
        return;
      } on ApiException catch (e) {
        // Older remote Freehand servers have no resume route; keep the rewind fallback for them.
        if (e.status != 404) rethrow;
      }
    }
    final user = timeline.entries.whereType<UserEntry>().where((e) => e.n != null).lastOrNull;
    if (user == null) return;
    var rewound = false;
    try {
      await api.rewind(id, user.n!, what: 'conversation');
      rewound = true;
      await refresh();
      await send(user.text, mode: 'steer', pictures: user.pictures);
    } catch (e) {
      if (!rewound) rethrow;
      throw DraftRecovery(text: user.text, pictures: user.pictures, cause: e);
    }
  }

  int? _lastFailedTurn() {
    for (final entry in timeline.entries.reversed) {
      if (entry is NoteEntry && entry.kind == 'turn_end' && entry.data['status'] == 'error') {
        final turn = entry.data['turn'];
        if (turn is int) return turn;
        if (turn is num && turn == turn.roundToDouble()) return turn.toInt();
        return null;
      }
    }
    return null;
  }

  Future<void> _reportDrafts(String check) async {
    try {
      await api.reportQuestionDrafts(id, check, _questionDrafts.toList());
    } catch (_) {
      // A missed draft report only lets an unanswered, non-blocking question expire.
    }
  }

  void markQuestionDraft(String requestId, bool drafted) {
    if (drafted) {
      _questionDrafts.add(requestId);
    } else {
      _questionDrafts.remove(requestId);
    }
  }

  Future<void> answerQuestion(String requestId, List<String>? answers) async {
    _questionDrafts.remove(requestId);
    await api.answerQuestion(id, requestId, answers);
  }

  Future<void> unqueue({String text = '', String queueId = ''}) async {
    try {
      state = await api.unqueue(id, text: text, queueId: queueId);
      if (_closed) return;
      timeline.state = state;
      notifyListeners();
    } on ApiException catch (e) {
      if (_closed) return;
      error = e.message;
      notifyListeners();
    }
  }

  Future<void> interrupt() async {
    try {
      await api.interrupt(id);
    } on ApiException catch (e) {
      if (_closed) return;
      error = e.message;
      notifyListeners();
    }
  }

  Future<void> configure(String key, Object? value, {String? connection}) async {
    state = await api.configure(id, key, value, connection: connection);
    if (_closed) return;
    timeline.state = state;
    notifyListeners();
  }

  Future<void> shell(String command, {bool share = true}) async {
    await api.shell(id, command, share: share);
  }

  Future<void> rename(String title) async {
    await api.rename(id, title);
    session = session.copyWith(title: title);
    timeline.title = title;
    notifyListeners();
  }

  void setTitle(String title) {
    session = session.copyWith(title: title);
    timeline.title = title;
    notifyListeners();
  }

  Future<void> refresh() async {
    final detail = await api.session(id);
    if (_closed) return;
    state = detail.state;
    timeline.reset(history: detail.history, state: detail.state, title: detail.state.title);
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _reconnect?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
