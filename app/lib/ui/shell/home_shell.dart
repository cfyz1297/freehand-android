import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/chat_controller.dart';
import '../chat/chat_screen.dart';
import '../sessions/activity_screen.dart';
import '../sessions/search_screen.dart';
import '../sessions/session_drawer.dart';
import '../sessions/usage_screen.dart';
import '../settings/settings_screen.dart';
import '../workbench/workbench_sheet.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  ChatController? _chat;
  AppState? _app;
  FreehandClient? _api;
  String? _draftCwd;
  String? _draftModel;
  String? _draftEffort;
  Timer? _fileDebounce;
  int _paletteGeneration = 0;
  int _fileQueryGeneration = 0;

  List<SlashCommand> _commands = const [];
  List<String> _files = const [];

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _app = app..addListener(_syncActiveChat);
    _api = app.api;
    _draftCwd = app.overview?.cwd;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPalette());
  }

  @override
  void dispose() {
    _app?.removeListener(_syncActiveChat);
    _fileDebounce?.cancel();
    super.dispose();
  }

  void _syncActiveChat() {
    if (!mounted) return;
    final app = _app!;
    final active = app.activeChat;
    final apiChanged = !identical(app.api, _api);
    _api = app.api;
    if (active == _chat && !apiChanged) return;
    if (active == null) {
      _clearActiveChat();
    } else {
      setState(() => _chat = active);
      _loadPalette();
    }
  }

  void _clearActiveChat() {
    setState(() {
      _chat = null;
      _commands = const [];
      _files = const [];
      _draftCwd = _app?.overview?.cwd;
      _draftModel = null;
      _draftEffort = null;
    });
    _loadPalette();
  }

  Future<void> _loadPalette() async {
    final generation = ++_paletteGeneration;
    final app = context.read<AppState>();
    final api = app.api;
    if (api == null) return;
    final cwd = _chat?.state?.project ?? _chat?.cwd ?? _draftCwd ?? app.overview?.cwd;
    try {
      final results = await Future.wait([
        api.commands(cwd: cwd, session: _chat?.id),
        api.files(cwd: cwd),
      ]);
      if (!mounted || generation != _paletteGeneration || !identical(app.api, api)) return;
      setState(() {
        _commands = results[0] as List<SlashCommand>;
        _files = results[1] as List<String>;
      });
    } catch (_) {
      // Palette suggestions are a convenience; a failure must not disturb the chat.
    }
  }

  void _newConversation({String? cwd, bool noProject = false}) {
    final app = context.read<AppState>();
    app.setActiveChat(null);
    setState(() {
      _chat = null;
      _draftCwd = noProject ? null : (cwd ?? app.overview?.cwd);
      _draftModel = null;
      _draftEffort = null;
    });
    _scaffold.currentState?.closeDrawer();
    _loadPalette();
  }

  Future<void> _newConversationWithModel(String connection, String model, String effort) async {
    final app = context.read<AppState>();
    final api = app.api;
    if (api != null && (app.overview?.connection ?? 'current') != connection) {
      try {
        await api.workbenchAction('connection', {
          'operation': 'activate',
          'id': connection,
          'model': model,
        });
        await app.refresh();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
        return;
      }
    }
    if (!mounted) return;
    final cwd = _chat?.cwd ?? _draftCwd ?? app.overview?.cwd;
    app.setActiveChat(null);
    setState(() {
      _chat = null;
      _draftCwd = cwd;
      _draftModel = model;
      _draftEffort = effort;
    });
    _scaffold.currentState?.closeDrawer();
    _loadPalette();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr(context, 'New conversation for $model', 'Новый разговор на $model'))),
    );
  }

  Future<void> _open(SessionRow row) async {
    final app = context.read<AppState>();
    final chat = app.chatFor(row);
    app.setActiveChat(chat);
    setState(() => _chat = chat);
    _scaffold.currentState?.closeDrawer();
    await _loadPalette();
  }

  Future<void> _sendDraft(String text, String mode, List<Map<String, String>> images) async {
    final app = context.read<AppState>();
    final api = app.api;
    if (api == null) throw ApiException('Freehand is not connected');
    if (app.overview?.ready != true) {
      throw ApiException('Add a model key first');
    }
    ChatController? chat;
    var cwd = _draftCwd;
    try {
      chat = await app.createSession(cwd: cwd, noProject: cwd == null);
    } on ApiException catch (e) {
      if (e.needsTrust && e.project != null) {
        if (!mounted) return;
        if (!identical(app.api, api)) throw ApiException('The connection changed while sending the message');
        final trusted = await _askTrust(e.project!);
        if (!mounted) return;
        if (!identical(app.api, api)) throw ApiException('The connection changed while sending the message');
        if (!trusted) rethrow;
        await api.trust(e.project!);
        if (!mounted) return;
        if (!identical(app.api, api)) throw ApiException('The connection changed while sending the message');
        cwd = e.project;
        chat = await app.createSession(cwd: cwd);
      } else {
        rethrow;
      }
    }
    if (!mounted) return;
    final created = chat;
    if (!identical(app.api, api) || !identical(app.chat(created.id), created)) {
      throw ApiException('The connection changed while sending the message');
    }
    if (_draftModel != null) await created.configure('model', _draftModel);
    if (!mounted) return;
    if (!identical(app.api, api) || !identical(app.chat(created.id), created)) {
      throw ApiException('The connection changed while sending the message');
    }
    if (_draftEffort != null) await created.configure('reasoning_effort', _draftEffort);
    if (!mounted) return;
    if (!identical(app.api, api) || !identical(app.chat(created.id), created)) {
      throw ApiException('The connection changed while sending the message');
    }
    app.setActiveChat(created);
    setState(() => _chat = created);
    await created.send(text, mode: mode, images: images);
    if (!mounted) return;
    await _loadPalette();
    await app.refresh();
  }

  Future<bool> _askTrust(String path) async {
    final p = context.colors;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Trust this folder?', style: context.text.headlineSmall),
        content: Text(
          'Freehand will read and may change files in\n$path.\n\nOnly continue for a project you own or trust.',
          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: const Text('Trust folder'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _changeDraftProject(String? path) {
    setState(() => _draftCwd = path);
    _loadPalette();
  }

  void _queryFiles(String query) {
    _fileDebounce?.cancel();
    final app = context.read<AppState>();
    final queryGeneration = ++_fileQueryGeneration;
    final api = app.api;
    if (api == null) return;
    final chat = _chat;
    final cwd = chat?.state?.project ?? _draftCwd ?? app.overview?.cwd;
    final generation = _paletteGeneration;
    _fileDebounce = Timer(const Duration(milliseconds: 260), () async {
      try {
        final files = await api.files(cwd: cwd, q: query);
        if (mounted &&
            queryGeneration == _fileQueryGeneration &&
            generation == _paletteGeneration &&
            identical(app.api, api) &&
            _chat == chat) {
          setState(() => _files = files);
        }
      } catch (_) {}
    });
  }

  Future<void> _openSearch() async {
    _scaffold.currentState?.closeDrawer();
    final selected = await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => const SearchScreen()));
    if (!mounted) return;
    if (selected is SessionRow) {
      await _open(selected);
    } else if (selected is ProjectGroup) {
      _newConversation(cwd: selected.path, noProject: selected.path == null);
    }
    await _loadPalette();
  }

  Future<void> _openUsage() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UsageScreen()));
  }

  Future<void> _openActivity() async {
    _scaffold.currentState?.closeDrawer();
    final selected = await Navigator.of(context).push<SessionRow>(MaterialPageRoute(builder: (_) => const ActivityScreen()));
    if (selected != null && mounted) await _open(selected);
  }

  Future<void> _openSettings() async {
    _scaffold.currentState?.closeDrawer();
    final app = context.read<AppState>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    if (!mounted) return;
    final active = app.activeChat;
    if (active != null && active != _chat) {
      setState(() => _chat = active);
      await _loadPalette();
    }
    await app.refresh();
  }

  void _openWorkbench() {
    final c = _chat;
    if (c == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start a conversation to open its workbench')));
      return;
    }
    showWorkbenchSheet(context, chat: c);
  }

  void _sessionRemoved(String id) {
    if (_chat?.id != id) return;
    _app!.setActiveChat(null);
    _clearActiveChat();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final body = MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(app.chatScale)),
      child: ChatScreen(
      chat: _chat,
      overview: app.overview,
      draftCwd: _draftCwd,
      onDraftSend: _sendDraft,
      onProject: _chat == null ? _changeDraftProject : (_) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start a new conversation to switch projects')));
      },
      onMenu: () => _scaffold.currentState?.openDrawer(),
      onSettings: _openSettings,
      onOpenWorkbench: _openWorkbench,
      onQueryFiles: _queryFiles,
      commands: _commands,
      files: _files,
      onDefaultModel: (model, effort) => setState(() {
        _draftModel = model;
        _draftEffort = effort;
      }),
      onNewConversationWithModel: _newConversationWithModel,
      ),
    );
    final drawer = SessionDrawer(
      state: app,
      activeId: _chat?.id,
      onNew: ({String? cwd, bool noProject = false}) => _newConversation(cwd: cwd, noProject: noProject),
      onOpen: _open,
      onSearch: _openSearch,
      onActivity: _openActivity,
      onUsage: _openUsage,
      onSettings: _openSettings,
      onEngine: _openSettings,
      onSessionRemoved: _sessionRemoved,
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(width: 336, child: drawer),
            Container(width: 0.7, color: context.colors.hairline),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      key: _scaffold,
      drawer: drawer,
      body: body,
    );
  }
}
