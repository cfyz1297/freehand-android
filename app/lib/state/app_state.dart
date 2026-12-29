import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/api_client.dart';
import '../data/models.dart';
import '../data/runtime.dart';
import '../core/feedback.dart';
import '../core/notifications.dart';
import '../core/server_url.dart';
import 'chat_controller.dart';

class AppState extends ChangeNotifier {
  AppState({RuntimeBridge? runtime, SharedPreferences? prefs})
      : _runtime = runtime ?? RuntimeBridge(),
        _prefs = prefs;

  final RuntimeBridge _runtime;
  SharedPreferences? _prefs;
  StreamSubscription<Map<String, dynamic>>? _runtimeEvents;

  RuntimeStatus runtime = RuntimeStatus.idle;
  FreehandClient? client;
  Overview? overview;
  SettingsSnapshot? settings;
  ModelsReply? models;
  bool loading = false;
  String? error;
  bool ready = false;
  bool manual = false;
  String appVersion = '';
  bool _connecting = false;
  int _connectionGeneration = 0;
  String language = 'system';
  double chatScale = 1.0;

  ThemeMode themeMode = ThemeMode.system;
  String accent = 'ember';
  bool showThinking = true;
  bool haptics = true;
  bool sounds = false;
  bool enterSends = false;
  bool notifyFinished = true;
  bool notifyFailed = true;
  String voiceLocale = 'system';
  String voiceName = '';
  bool voiceOffline = false;
  String speechService = '';

  final Map<String, ChatController> _chats = {};
  ChatController? _activeChat;

  ChatController? get activeChat => _activeChat != null && _chats[_activeChat!.id] == _activeChat ? _activeChat : null;
  void setActiveChat(ChatController? chat) {
    _activeChat = chat;
    _disposeInactiveIdleChats();
  }

  void _disposeInactiveIdleChats() {
    final stale = _chats.entries
        .where((entry) => !identical(entry.value, _activeChat) && !entry.value.busy)
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final id in stale) {
      _chats.remove(id)?.dispose();
    }
  }

  FreehandClient? get api => client;
  RuntimeStatus get status => runtime;

  static const accents = <String, Color>{
    'ember': Color(0xFFF26A1B),
    'violet': Color(0xFF6D4AFF),
    'ocean': Color(0xFF2D8CFF),
    'moss': Color(0xFF2F8F5B),
    'ink': Color(0xFF3B3A36),
  };

  Color get accentColor => accents[accent] ?? accents['ember']!;

  Locale? get locale => switch (language) {
        'ru' => const Locale('ru'),
        'en' => const Locale('en'),
        _ => null,
      };

  Future<void> setLanguage(String value) async {
    language = value;
    await _prefs?.setString('language', value);
    notifyListeners();
  }

  Future<void> setChatScale(double value) async {
    chatScale = value.clamp(0.85, 1.35);
    await _prefs?.setDouble('chat_scale', chatScale);
    notifyListeners();
  }

  Future<void> init() async {
    _prefs = _prefs ?? await SharedPreferences.getInstance();
    final savedTheme = _prefs!.getString('theme') ?? 'system';
    themeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    accent = _prefs!.getString('accent') ?? 'ember';
    showThinking = _prefs!.getBool('show_thinking') ?? true;
    language = _prefs!.getString('language') ?? 'system';
    chatScale = _prefs!.getDouble('chat_scale') ?? 1.0;
    haptics = _prefs!.getBool('haptics') ?? true;
    sounds = _prefs!.getBool('sounds') ?? false;
    enterSends = _prefs!.getBool('enter_sends') ?? false;
    notifyFinished = _prefs!.getBool('notify_finished') ?? true;
    notifyFailed = _prefs!.getBool('notify_failed') ?? true;
    final savedVoice = _prefs!.getString('voice_locale') ?? 'system';
    voiceLocale = const {'system', 'en', 'ru'}.contains(savedVoice) ? savedVoice : 'system';
    voiceName = _sanitizeVoiceName(_prefs!.getString('voice_name') ?? '');
    voiceOffline = _prefs!.getBool('voice_offline') ?? false;
    speechService = _sanitizeSpeechService(_prefs!.getString('speech_service') ?? '');
    AppFeedback.haptics = haptics;
    AppFeedback.sounds = sounds;
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      // Widget tests and preview builds have no platform package info.
    }
    notifyListeners();

    final savedUrl = _prefs!.getString('manual_url');
    final legacyToken = _prefs!.getString('manual_token');
    var migrationFailed = false;
    if (legacyToken != null && legacyToken.isNotEmpty) {
      final saved = await _runtime.saveToken(legacyToken);
      await _prefs!.remove('manual_token');
      if (!saved) {
        migrationFailed = true;
        error = 'Could not move the saved server token into secure storage. Enter the token again.';
      }
    }
    final savedToken = migrationFailed ? null : await _runtime.loadToken();
    if (migrationFailed) {
      manual = true;
    } else if (savedUrl != null && savedUrl.isNotEmpty && savedToken != null && savedToken.isNotEmpty) {
      manual = true;
      try {
        final safeUrl = parseServerUrl(savedUrl).toString();
        if (safeUrl != savedUrl) await _prefs!.setString('manual_url', safeUrl);
        await _connect(safeUrl, savedToken);
      } catch (e) {
        error = 'Saved server address is not allowed: $e';
      }
    } else {
      runtime = await _runtime.status();
      _listenRuntime();
      if (runtime.running) {
        await _connect(runtime.url!, runtime.token!);
      } else if (runtime.installed) {
        unawaited(_startRuntime());
      }
    }
    notifyListeners();
  }

  void _listenRuntime() {
    _runtimeEvents ??= _runtime.events.listen((event) {
      if (event['type'] == 'status') {
        runtime = RuntimeStatus.fromJson(event);
        if (runtime.running && client == null) {
          unawaited(_connect(runtime.url!, runtime.token!));
        }
        if (runtime.failed) error = runtime.error;
        notifyListeners();
      }
    });
  }

  Future<void> installAndStart() async {
    error = null;
    runtime = runtime.copyWith(phase: 'installing', progress: 0, message: 'Preparing the Linux environment');
    notifyListeners();
    try {
      _listenRuntime();
      runtime = await _runtime.install();
      notifyListeners();
      if (runtime.installed) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        await _startRuntime();
        if (!runtime.running && runtime.installed) {
          await Future<void>.delayed(const Duration(seconds: 1));
          await _startRuntime();
        }
      } else if (runtime.error == null) {
        error = 'The runtime did not finish installing. Tap Try again and check the engine log.';
        runtime = runtime.copyWith(phase: 'error', error: error);
        notifyListeners();
      }
    } on PlatformException catch (e) {
      error = e.message ?? 'Could not install the runtime';
      runtime = runtime.copyWith(phase: 'error', error: error);
      notifyListeners();
    }
  }

  Future<void> _startRuntime() async {
    try {
      runtime = await _runtime.start();
      notifyListeners();
      if (runtime.running) await _connect(runtime.url!, runtime.token!);
    } on PlatformException catch (e) {
      error = e.message ?? 'Could not start Freehand';
      runtime = runtime.copyWith(phase: 'error', error: error);
      notifyListeners();
    }
  }

  bool get phoneStorage => _prefs?.getBool('phone_storage') ?? false;

  Future<void> setPhoneStorage(bool enabled) async {
    await _runtime.setPhoneStorage(enabled);
    await _prefs?.setBool('phone_storage', enabled);
    notifyListeners();
  }

  Future<String> engineLogs() => _runtime.logs();

  Future<void> restartRuntime() async {
    runtime = await _runtime.restart();
    if (runtime.running) await _connect(runtime.url!, runtime.token!);
    notifyListeners();
  }

  Future<void> stopRuntime() async {
    runtime = await _runtime.stop();
    await disconnect();
  }

  Future<void> resetRuntime({bool deleteData = false}) async {
    error = null;
    runtime = await _runtime.resetRuntime(deleteData: deleteData);
    if (deleteData) {
      await _prefs?.remove('manual_url');
      await _prefs?.remove('manual_token');
      await _runtime.clearToken();
      manual = false;
    }
    if (!manual) await disconnect();
    notifyListeners();
  }

  Future<void> connectManual(String url, String token) async {
    if (_connecting) throw StateError('A connection attempt is already in progress');
    final safeUrl = parseServerUrl(url).toString();
    _connecting = true;
    final generation = ++_connectionGeneration;
    final previousUrl = _prefs?.getString('manual_url');
    final previousError = error;
    final previousReady = ready;
    String? previousToken;
    try {
      previousToken = await _runtime.loadToken();
      if (!await _runtime.saveToken(token)) {
        throw StateError('Could not store the server token securely');
      }
      final savedUrl = await _prefs?.setString('manual_url', safeUrl) ?? true;
      final removedLegacy = await _prefs?.remove('manual_token') ?? true;
      if (!savedUrl || !removedLegacy) {
        throw StateError('Could not save the server address');
      }
    } catch (_) {
      _connecting = false;
      if (previousToken != null && previousToken.isNotEmpty) {
        await _runtime.saveToken(previousToken);
      } else {
        await _runtime.clearToken();
      }
      if (previousUrl != null && previousUrl.isNotEmpty) {
        await _prefs?.setString('manual_url', previousUrl);
      } else {
        await _prefs?.remove('manual_url');
      }
      rethrow;
    }
    if (generation != _connectionGeneration) {
      _connecting = false;
      await _runtime.clearToken();
      await _prefs?.remove('manual_url');
      throw StateError('Connection cancelled');
    }
    final connected = await _connect(safeUrl, token, reserved: true);
    final cancelled = _connectionGeneration != generation;
    if (!connected) {
      final failure = error ?? 'Could not connect to the server';
      if (cancelled) {
        await _runtime.clearToken();
        await _prefs?.remove('manual_url');
      } else {
        if (previousToken != null && previousToken.isNotEmpty) {
          await _runtime.saveToken(previousToken);
        } else {
          await _runtime.clearToken();
        }
        if (previousUrl != null && previousUrl.isNotEmpty) {
          await _prefs?.setString('manual_url', previousUrl);
        } else {
          await _prefs?.remove('manual_url');
        }
        error = previousError;
        ready = previousReady;
        notifyListeners();
      }
      throw StateError(cancelled ? 'Connection cancelled' : failure);
    }
    if (cancelled) {
      await _runtime.clearToken();
      await _prefs?.remove('manual_url');
      throw StateError('Connection cancelled');
    }
    manual = true;
    runtime = RuntimeStatus(phase: 'running', url: safeUrl, token: token, installed: true);
    notifyListeners();
  }

  Future<void> disconnect() async {
    _connectionGeneration++;
    _disposeChats();
    client?.close();
    client = null;
    overview = null;
    settings = null;
    models = null;
    ready = false;
    notifyListeners();
  }

  void _disposeChats() {
    for (final chat in _chats.values) {
      chat.dispose();
    }
    _chats.clear();
    _activeChat = null;
  }

  Future<bool> _connect(String url, String token, {bool reserved = false}) async {
    if (_connecting && !reserved) return false;
    if (!reserved) {
      _connecting = true;
      _connectionGeneration++;
    }
    final generation = _connectionGeneration;
    final previous = client;
    final next = FreehandClient(baseUrl: url, token: token);
    var ok = false;
    try {
      await next.ping();
      if (generation != _connectionGeneration) {
        next.close();
        return false;
      }
      client = next;
      await refresh();
      if (generation != _connectionGeneration) {
        next.close();
        if (identical(client, next)) client = null;
        return false;
      }
      if (overview == null || error != null) {
        throw ApiException(error ?? 'Could not load the server data');
      }
      ready = true;
      if (!identical(previous, next)) {
        // Controllers hold the old HTTP client and session ids from the previous server.
        _disposeChats();
        previous?.close();
      }
      ok = true;
    } catch (e) {
      next.close();
      if (generation != _connectionGeneration) return false;
      if (identical(client, next)) client = previous;
      ready = false;
      error = e is ApiException ? e.message : '$e';
    } finally {
      _connecting = false;
    }
    if (generation != _connectionGeneration) return false;
    notifyListeners();
    return ok;
  }

  Future<void> retryConnection() async {
    final r = runtime;
    if (r.url != null && r.token != null) {
      await _connect(r.url!, r.token!);
    } else {
      await _startRuntime();
    }
  }

  Future<void> refresh() async {
    final api = client;
    if (api == null) return;
    loading = true;
    notifyListeners();
    try {
      final overview = await api.overview(projects: 80);
      if (!identical(client, api)) return;
      final settings = await api.settings();
      if (!identical(client, api)) return;
      // A missing model list (no key yet) must not hide the conversations.
      ModelsReply nextModels;
      try {
        nextModels = await api.models();
      } on ApiException {
        if (!identical(client, api)) return;
        nextModels = ModelsReply(models: const [], current: overview.model, modelsScope: overview.modelsScope, efforts: const {});
      }
      if (!identical(client, api)) return;
      this.overview = overview;
      this.settings = settings;
      models = nextModels;
      ready = true;
      error = null;
    } catch (e) {
      if (!identical(client, api)) return;
      error = e is ApiException ? e.message : '$e';
    } finally {
      if (identical(client, api)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// Light refresh used after turns and titles: the sidebar changes, the connection settings do not.
  Future<void> refreshOverview() async {
    final api = client;
    if (api == null) return;
    try {
      final overview = await api.overview(projects: 80);
      if (!identical(client, api)) return;
      this.overview = overview;
      notifyListeners();
    } catch (_) {
      // Keep the last good sidebar while the next turn or reconnect refreshes it.
    }
  }

  ChatController chatFor(SessionRow row, {String? cwd, bool loadImmediately = true}) {
    final existing = _chats[row.id];
    if (existing != null) return existing;
    final controller = ChatController(
      api: client!,
      session: row,
      cwd: cwd ?? overview?.cwd,
      onTitle: (title) {
        unawaited(refreshOverview());
      },
      onRefreshList: refreshOverview,
      onFinished: (title) {
        if (notifyFinished) Notifications.turnFinished(title);
      },
      onFailed: (message) {
        if (notifyFailed) Notifications.failed(message);
      },
    );
    _chats[row.id] = controller;
    if (loadImmediately) controller.load();
    return controller;
  }

  ChatController? chat(String id) => _chats[id];

  Future<ChatController> createSession({String? cwd, bool noProject = false}) async {
    final api = client;
    if (api == null) throw ApiException('Freehand is not connected');
    final id = await api.createSession(cwd: cwd, noProject: noProject);
    if (!identical(client, api)) {
      throw ApiException('The connection changed while creating the conversation');
    }
    final detail = await api.session(id);
    if (!identical(client, api)) {
      throw ApiException('The connection changed while creating the conversation');
    }
    final row = SessionRow(
      id: id,
      title: detail.state.title,
      project: cwd == null ? 'No project' : cwd.split('/').last,
      busy: detail.state.busy,
    );
    final chat = chatFor(row, cwd: detail.state.cwd, loadImmediately: false);
    // The list refresh and the first history load must both finish before the first send.
    await chat.load();
    if (!identical(client, api) || !identical(_chats[id], chat)) {
      if (identical(_chats[id], chat)) _chats.remove(id)?.dispose();
      throw ApiException('The connection changed while creating the conversation');
    }
    await refresh();
    if (!identical(client, api) || !identical(_chats[id], chat)) {
      if (identical(_chats[id], chat)) _chats.remove(id)?.dispose();
      throw ApiException('The connection changed while creating the conversation');
    }
    return chat;
  }

  Future<ChatController> startDiagnosticsChat(String prompt) async {
    if (overview?.ready != true) throw ApiException('Add a model key first');
    final chat = await createSession(cwd: overview?.cwd, noProject: overview?.cwd == null);
    try {
      await chat.send(prompt, mode: 'steer');
    } catch (_) {
      if (identical(_chats[chat.id], chat)) _chats.remove(chat.id)?.dispose();
      try {
        await chat.api.deleteSession(chat.id);
      } catch (_) {}
      await refresh();
      rethrow;
    }
    return chat;
  }

  Future<void> renameSession(String id, String title) async {
    await client?.rename(id, title);
    _chats[id]?.setTitle(title);
    await refresh();
  }

  Future<void> pinSession(SessionRow row, bool pinned) async {
    await client?.flag(row.id, 'pinned', pinned);
    await refresh();
  }

  Future<void> pinSessions(Iterable<String> ids, bool pinned) async {
    final list = ids.toList();
    Object? firstError;
    try {
      for (final id in list) {
        try {
          await client?.flag(id, 'pinned', pinned);
        } catch (e) {
          firstError ??= e;
        }
      }
    } finally {
      await refresh();
    }
    if (firstError != null) throw firstError;
  }

  Future<void> archiveSession(String id) async {
    await client?.flag(id, 'archived', true);
    _chats.remove(id)?.dispose();
    await refresh();
  }

  Future<void> archiveSessions(Iterable<String> ids, {void Function(String id)? onRemoved}) async {
    final list = ids.toList();
    Object? firstError;
    try {
      for (final id in list) {
        try {
          await client?.flag(id, 'archived', true);
          _chats.remove(id)?.dispose();
          onRemoved?.call(id);
        } catch (e) {
          firstError ??= e;
        }
      }
    } finally {
      await refresh();
    }
    if (firstError != null) throw firstError;
  }

  Future<void> deleteSession(String id) async {
    await client?.deleteSession(id);
    _chats.remove(id)?.dispose();
    await refresh();
  }

  Future<void> deleteSessions(Iterable<String> ids, {void Function(String id)? onRemoved}) async {
    final list = ids.toList();
    Object? firstError;
    try {
      for (final id in list) {
        try {
          await client?.deleteSession(id);
          _chats.remove(id)?.dispose();
          onRemoved?.call(id);
        } catch (e) {
          firstError ??= e;
        }
      }
    } finally {
      await refresh();
    }
    if (firstError != null) throw firstError;
  }

  Future<void> setTheme(ThemeMode mode) async {
    themeMode = mode;
    await _prefs?.setString('theme', mode == ThemeMode.light ? 'light' : mode == ThemeMode.dark ? 'dark' : 'system');
    notifyListeners();
  }

  Future<void> setAccent(String value) async {
    accent = value;
    await _prefs?.setString('accent', value);
    notifyListeners();
  }

  Future<void> setShowThinking(bool value) async {
    showThinking = value;
    await _prefs?.setBool('show_thinking', value);
    notifyListeners();
  }

  Future<void> setHaptics(bool value) async {
    haptics = value;
    AppFeedback.haptics = value;
    await _prefs?.setBool('haptics', value);
    notifyListeners();
  }

  Future<void> setSounds(bool value) async {
    sounds = value;
    AppFeedback.sounds = value;
    await _prefs?.setBool('sounds', value);
    notifyListeners();
  }

  Future<void> setEnterSends(bool value) async {
    enterSends = value;
    await _prefs?.setBool('enter_sends', value);
    notifyListeners();
  }

  Future<void> setNotifyFinished(bool value) async {
    notifyFinished = value;
    await _prefs?.setBool('notify_finished', value);
    notifyListeners();
  }

  Future<void> setNotifyFailed(bool value) async {
    notifyFailed = value;
    await _prefs?.setBool('notify_failed', value);
    notifyListeners();
  }

  Future<void> setVoiceLocale(String value) async {
    voiceLocale = const {'system', 'en', 'ru'}.contains(value) ? value : 'system';
    await _prefs?.setString('voice_locale', voiceLocale);
    notifyListeners();
  }

  String _sanitizeVoiceName(String value) {
    final trimmed = value.trim();
    if (trimmed.length > 200 || RegExp(r'[\x00-\x1f]').hasMatch(trimmed)) return '';
    return trimmed;
  }

  Future<void> setVoiceName(String value) async {
    voiceName = _sanitizeVoiceName(value);
    await _prefs?.setString('voice_name', voiceName);
    notifyListeners();
  }

  Future<void> setVoiceOffline(bool value) async {
    voiceOffline = value;
    await _prefs?.setBool('voice_offline', value);
    notifyListeners();
  }

  String _sanitizeSpeechService(String value) {
    final trimmed = value.trim();
    if (trimmed.length > 300 || RegExp(r'[\x00-\x1f]').hasMatch(trimmed)) return '';
    return trimmed;
  }

  Future<void> setSpeechService(String value) async {
    speechService = _sanitizeSpeechService(value);
    await _prefs?.setString('speech_service', speechService);
    notifyListeners();
  }

  Future<void> logoutManual() async {
    await _prefs?.remove('manual_url');
    await _prefs?.remove('manual_token');
    await _runtime.clearToken();
    manual = false;
    await disconnect();
    runtime = await _runtime.status();
    notifyListeners();
  }

  @override
  void dispose() {
    _connectionGeneration++;
    _connecting = false;
    _runtimeEvents?.cancel();
    _disposeChats();
    client?.close();
    client = null;
    super.dispose();
  }
}
