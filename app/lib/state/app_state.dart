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

  final Map<String, ChatController> _chats = {};
  ChatController? _activeChat;

  ChatController? get activeChat => _activeChat != null && _chats[_activeChat!.id] == _activeChat ? _activeChat : null;
  void setActiveChat(ChatController? chat) => _activeChat = chat;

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
    if (legacyToken != null && legacyToken.isNotEmpty && await _runtime.saveToken(legacyToken)) {
      await _prefs!.remove('manual_token');
    }
    final savedToken = await _runtime.loadToken() ?? legacyToken;
    if (savedUrl != null && savedUrl.isNotEmpty && savedToken != null && savedToken.isNotEmpty) {
      manual = true;
      await _connect(savedUrl, savedToken);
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
    notifyListeners();
  }

  Future<void> connectManual(String url, String token) async {
    if (!await _runtime.saveToken(token)) {
      throw StateError('Could not store the server token securely');
    }
    manual = true;
    runtime = RuntimeStatus(phase: 'running', url: url, token: token, installed: true);
    await _prefs?.setString('manual_url', url);
    await _prefs?.remove('manual_token');
    await _connect(url, token);
    notifyListeners();
  }

  Future<void> disconnect() async {
    for (final chat in _chats.values) {
      chat.dispose();
    }
    _chats.clear();
    client?.close();
    client = null;
    overview = null;
    settings = null;
    models = null;
    ready = false;
    notifyListeners();
  }

  Future<void> _connect(String url, String token) async {
    if (_connecting) return;
    _connecting = true;
    final previous = client;
    final next = FreehandClient(baseUrl: url, token: token);
    try {
      await next.ping();
      client = next;
      await refresh();
      ready = overview != null && error == null;
      if (!identical(previous, next)) previous?.close();
    } catch (e) {
      next.close();
      if (identical(client, next)) client = previous;
      ready = false;
      error = e is ApiException ? e.message : '$e';
    } finally {
      _connecting = false;
    }
    notifyListeners();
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
      final settings = await api.settings();
      this.overview = overview;
      this.settings = settings;
      // A missing model list (no key yet) must not hide the conversations.
      try {
        models = await api.models();
      } on ApiException {
        models = ModelsReply(models: const [], current: overview.model, modelsScope: overview.modelsScope, efforts: const {});
      }
      ready = true;
      error = null;
    } catch (e) {
      error = e is ApiException ? e.message : '$e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  ChatController chatFor(SessionRow row, {String? cwd}) {
    final existing = _chats[row.id];
    if (existing != null) return existing;
    final controller = ChatController(
      api: client!,
      session: row,
      cwd: cwd ?? overview?.cwd,
      onTitle: (title) {
        unawaited(refresh());
      },
      onRefreshList: refresh,
      onFinished: (title) {
        if (notifyFinished) Notifications.turnFinished(title);
      },
      onFailed: (message) {
        if (notifyFailed) Notifications.failed(message);
      },
    );
    _chats[row.id] = controller;
    controller.load();
    return controller;
  }

  ChatController? chat(String id) => _chats[id];

  Future<ChatController> createSession({String? cwd, bool noProject = false}) async {
    final api = client;
    if (api == null) throw ApiException('Freehand is not connected');
    final id = await api.createSession(cwd: cwd, noProject: noProject);
    final detail = await api.session(id);
    final row = SessionRow(
      id: id,
      title: detail.state.title,
      project: cwd == null ? 'No project' : cwd.split('/').last,
      busy: detail.state.busy,
    );
    final chat = chatFor(row, cwd: detail.state.cwd);
    // The list refresh and the first history load must both finish before the first send.
    await chat.load();
    await refresh();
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

  Future<void> archiveSession(String id) async {
    await client?.flag(id, 'archived', true);
    _chats.remove(id)?.dispose();
    await refresh();
  }

  Future<void> deleteSession(String id) async {
    await client?.deleteSession(id);
    _chats.remove(id)?.dispose();
    await refresh();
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

  Future<void> logoutManual() async {
    await _prefs?.remove('manual_url');
    await _prefs?.remove('manual_token');
    await _runtime.clearToken();
    manual = false;
    await disconnect();
  }

  @override
  void dispose() {
    _runtimeEvents?.cancel();
    for (final chat in _chats.values) {
      chat.dispose();
    }
    client?.close();
    super.dispose();
  }
}
