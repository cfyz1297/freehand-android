import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/draft_text.dart';
import '../../core/camera.dart';
import '../../core/image_metadata.dart';
import '../../core/i18n.dart';
import '../../core/motion.dart';
import '../../core/share_card.dart';
import '../../core/theme.dart';
import '../../core/voice.dart';
import '../../data/chat_timeline.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/chat_controller.dart';
import '../common/fade_in.dart';
import '../common/image_viewer.dart';
import '../common/pressable.dart';
import 'composer.dart';
import 'message_view.dart';
import 'model_catalog.dart';
import 'pickers.dart';
import 'provider_sheet.dart';
import 'question_card.dart';
import 'session_sheet.dart';
import 'share_card.dart';
import 'welcome_view.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.chat,
    required this.overview,
    required this.draftCwd,
    required this.onDraftSend,
    required this.onProject,
    required this.onMenu,
    required this.onSettings,
    required this.onOpenWorkbench,
    required this.onQueryFiles,
    this.commands = const [],
    this.files = const [],
    this.onDefaultModel,
    this.onNewConversationWithModel,
  });

  final ChatController? chat;
  final Overview? overview;
  final String? draftCwd;
  final Future<void> Function(String text, String mode, List<Map<String, String>> images) onDraftSend;
  final ValueChanged<String?> onProject;
  final VoidCallback onMenu;
  final VoidCallback onSettings;
  final VoidCallback onOpenWorkbench;
  final ValueChanged<String> onQueryFiles;
  final List<SlashCommand> commands;
  final List<String> files;
  final void Function(String model, String effort)? onDefaultModel;
  final void Function(String connection, String model, String effort)? onNewConversationWithModel;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _maxImages = 8;
  final _composer = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _stick = true;
  bool _scrolled = false;
  int _lastRevision = -1;
  bool _sendingDraft = false;
  bool _listening = false;
  bool _dictateCancelled = false;
  TextEditingValue? _dictateBase;
  StreamSubscription<String>? _partialSub;
  final List<_Attachment> _attachments = [];
  final _noChat = ValueNotifier<int>(0);

  ChatController? get chat => widget.chat;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _attach(chat);
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom(force: true));
    unawaited(_recoverLostPhotos());
  }

  @override
  void didUpdateWidget(covariant ChatScreen old) {
    super.didUpdateWidget(old);
    if (old.chat != widget.chat) {
      old.chat?.removeListener(_onChat);
      _attach(widget.chat);
      _lastRevision = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom(force: true));
    }
  }

  void _attach(ChatController? next) {
    next?.addListener(_onChat);
    if (next != null) _lastRevision = next.timeline.revision;
  }

  void _onChat() {
    final c = chat;
    if (c == null || !mounted) return;
    final changed = c.timeline.revision != _lastRevision;
    _lastRevision = c.timeline.revision;
    if (changed) {
      if (_stick) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
      } else {
        setState(() {});
      }
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final atBottom = _scroll.position.maxScrollExtent - _scroll.offset < 150;
    final nearTop = _scroll.offset > 6;
    if (atBottom != _stick) setState(() => _stick = atBottom);
    if (nearTop != _scrolled) setState(() => _scrolled = nearTop);
  }

  void _toBottom({bool force = false}) {
    if (!_scroll.hasClients) return;
    if (!force && !_stick) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: AppMotion.of(context, const Duration(milliseconds: 240)),
      curve: AppMotion.enter,
    );
  }

  @override
  void dispose() {
    chat?.removeListener(_onChat);
    _partialSub?.cancel();
    _composer.dispose();
    _focus.dispose();
    _scroll.dispose();
    _noChat.dispose();
    super.dispose();
  }

  Future<void> _send(String text, String mode) async {
    final images = _attachments
        .map((a) => {'name': a.name, 'data': base64Encode(a.bytes)})
        .toList(growable: false);
    final c = chat;
    if (c == null) {
      if (_sendingDraft) return;
      setState(() => _sendingDraft = true);
      try {
        await widget.onDraftSend(text, mode, images);
        if (!mounted) return;
        setState(() {
          _attachments.clear();
          _stick = true;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
        rethrow;
      } finally {
        if (mounted) setState(() => _sendingDraft = false);
      }
      return;
    }
    try {
      await c.send(text, mode: mode, images: images);
      if (!mounted) return;
      setState(() {
        _attachments.clear();
        _stick = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
      rethrow;
    }
  }

  Future<void> _recoverDraft(DraftRecovery recovery) async {
    if (!mounted) return;
    final merged = mergeRecoveredDraft(_composer.text, recovery.text);
    if (merged != _composer.text) {
      _composer.text = merged;
      _composer.selection = TextSelection.collapsed(offset: merged.length);
      _focus.requestFocus();
    }
    final c = chat;
    if (c == null) return;
    for (final name in recovery.pictures) {
      if (_attachments.length >= _maxImages) break;
      if (_attachments.any((a) => a.name == name)) continue;
      try {
        final bytes = await c.api.imageBytes(c.id, name);
        if (!mounted) return;
        setState(() => _attachments.add(_Attachment(name, bytes)));
      } catch (_) {
        // The text is still restored; the user can attach the picture again.
      }
    }
  }

  Future<void> _dictate() async {
    if (_listening) {
      _dictateCancelled = true;
      await Voice.cancel();
      return;
    }
    _dictateBase = _composer.value;
    _dictateCancelled = false;
    setState(() => _listening = true);
    _partialSub = Voice.partials.listen((text) {
      if (mounted && !_dictateCancelled) _applyDictation(text);
    });
    final app = context.read<AppState>();
    try {
      final text = await Voice.listen(
        locale: app.voiceLocale,
        preferOffline: app.voiceOffline,
        service: app.speechService,
      );
      if (!mounted) return;
      if (_dictateCancelled) return;
      await _partialSub?.cancel();
      _partialSub = null;
      if (!mounted) return;
      if (text == null) {
        _restoreDictation();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context, 'Voice input is unavailable or nothing was recognized', 'Голосовой ввод недоступен или речь не распознана')),
        ));
        return;
      }
      _applyDictation(text);
      _focus.requestFocus();
    } finally {
      await _partialSub?.cancel();
      _partialSub = null;
      if (_dictateCancelled && mounted) _restoreDictation();
      _dictateBase = null;
      if (mounted) setState(() => _listening = false);
    }
  }

  void _applyDictation(String text) {
    final base = _dictateBase;
    if (base == null) return;
    final start = (base.selection.start >= 0 ? base.selection.start : base.text.length).clamp(0, base.text.length);
    final end = (base.selection.end >= 0 ? base.selection.end : base.text.length).clamp(start, base.text.length);
    _composer.value = TextEditingValue(
      text: base.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
  }

  void _restoreDictation() {
    final base = _dictateBase;
    if (base != null) _composer.value = base;
  }

  Future<void> _openAttachmentMenu() async {
    final p = context.colors;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: p.ink),
              title: Text(tr(context, 'Photo library', 'Галерея')),
              onTap: () => Navigator.pop(context, 'library'),
            ),
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: p.ink),
              title: Text(tr(context, 'Take a photo', 'Сделать фото')),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'library') {
      await _pickImage();
    } else if (choice == 'camera') {
      await _takePhoto();
    }
  }

  Future<void> _takePhoto() async {
    if (_attachments.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Up to 8 images', 'Не больше 8 изображений'))));
      return;
    }
    try {
      final photo = await capturePhoto();
      if (photo == null || !mounted) return;
      if (_attachments.length >= _maxImages) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Up to 8 images', 'Не больше 8 изображений'))));
        return;
      }
      if (photo.bytes.length > 4 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${photo.name} is larger than 4 MB')));
        return;
      }
      setState(() => _attachments.add(_Attachment(photo.name, photo.bytes)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _recoverLostPhotos() async {
    try {
      final photos = await recoverLostCameraImages();
      if (!mounted || photos.isEmpty) return;
      for (final photo in photos) {
        if (_attachments.length >= _maxImages) break;
        if (photo.bytes.length > 4 * 1024 * 1024) continue;
        setState(() => _attachments.add(_Attachment(photo.name, photo.bytes)));
      }
    } catch (_) {
      // Losing a recovered camera result must not break opening the composer.
    }
  }

  Future<void> _pickImage() async {
    if (_attachments.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Up to 8 images', 'Не больше 8 изображений'))));
      return;
    }
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final next = <_Attachment>[];
    for (final file in files) {
      final Uint8List bytes;
      try {
        bytes = stripImageMetadata(await file.readAsBytes());
      } on ImageSanitizeException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${file.name}: $e')));
        }
        continue;
      }
      if (bytes.length > 4 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${file.name} is larger than 4 MB')));
        }
        continue;
      }
      if (_attachments.length + next.length >= _maxImages) break;
      next.add(_Attachment(file.name, bytes));
    }
    if (next.isNotEmpty && mounted) setState(() => _attachments.addAll(next));
  }

  Future<void> _showPicture(String name) async {
    final c = chat;
    if (c == null) return;
    try {
      final entries = c.timeline.entries.whereType<UserEntry>().toList().reversed;
      var group = <String>[name];
      for (final entry in entries) {
        if (entry.pictures.contains(name)) {
          group = entry.pictures;
          break;
        }
      }
      final bytes = await Future.wait(group.map((item) => c.api.imageBytes(c.id, item)));
      if (!mounted) return;
      await showImageGallery(
        context: context,
        items: [
          for (var i = 0; i < group.length; i++) ImageGalleryItem(name: group[i], bytes: bytes[i]),
        ],
        initialIndex: group.indexOf(name),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _pickModel() async {
    final app = context.read<AppState>();
    final state = chat?.state;
    final current = state?.model.isNotEmpty == true ? state!.model : (widget.overview?.model ?? '');
    final effort = state?.effort.isNotEmpty == true ? state!.effort : (widget.overview?.reasoningEffort ?? 'high');
    final choice = await showModelCatalog(
      context,
      app: app,
      connection: app.overview?.connection ?? 'current',
      model: current,
      effort: effort,
    );
    if (choice == null) return;
    final active = app.overview?.connection ?? 'current';
    final wantsAnotherConnection = choice.connection != active;
    final sessionMismatch = _connectionChanged(chat, app);
    if (chat != null && (wantsAnotherConnection || sessionMismatch)) {
      if (widget.onNewConversationWithModel == null) return;
      if (!mounted) return;
      final start = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: context.colors.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(tr(context, 'Start a new conversation?', 'Начать новый разговор?'),
              style: context.text.headlineSmall),
          content: Text(
            tr(context,
                'This model belongs to another connection. The current conversation keeps its old model.',
                'Эта модель из другого подключения. Текущий разговор останется на старой модели.'),
            style: context.text.bodySmall?.copyWith(color: context.colors.muted),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: context.colors.ink, foregroundColor: context.colors.bg),
              child: Text(tr(context, 'New conversation', 'Новый разговор')),
            ),
          ],
        ),
      );
      if (start == true) widget.onNewConversationWithModel!(choice.connection, choice.model, choice.effort);
      return;
    }
    if (chat != null) {
      await chat!.configure('model', choice.model);
      if (choice.effort.isNotEmpty) await chat!.configure('reasoning_effort', choice.effort);
      // Keep the connection's default in step with the chat choice, so the
      // next new conversation does not silently fall back to the old model.
      if (active.isNotEmpty) {
        try {
          await app.api?.workbenchAction('connection', {
            'operation': 'activate',
            'id': active,
            'model': choice.model,
          });
        } catch (_) {}
      }
    } else {
      if (wantsAnotherConnection && app.api != null) {
        await app.api!.workbenchAction('connection', {
          'operation': 'activate',
          'id': choice.connection,
          'model': choice.model,
        });
        await app.refresh();
      }
      widget.onDefaultModel?.call(choice.model, choice.effort);
    }
  }

  void _quote(String text) {
    final quoted = text.trim().split('\n').take(6).map((line) => '> $line').join('\n');
    final existing = _composer.text.trim();
    _composer.text = existing.isEmpty ? '$quoted\n\n' : '${_composer.text}\n$quoted\n\n';
    _composer.selection = TextSelection.collapsed(offset: _composer.text.length);
    _focus.requestFocus();
  }

  Future<void> _editLast(ChatController c) async {
    try {
      final text = await c.editLast();
      if (text == null) return;
      _composer.text = text;
      _composer.selection = TextSelection.collapsed(offset: text.length);
      _focus.requestFocus();
    } catch (e) {
      if (e is DraftRecovery) await _recoverDraft(e);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _retryTurn(ChatController c) async {
    try {
      await c.retryLast();
    } catch (e) {
      if (e is DraftRecovery) await _recoverDraft(e);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _sendQueuedNow(ChatController c, String text) async {
    await c.unqueue(text: text);
    await c.send(text, mode: 'steer');
  }

  Future<void> _undoQueued(ChatController c, String text) async {
    await c.unqueue(text: text);
    _composer.text = text;
    _composer.selection = TextSelection.collapsed(offset: text.length);
    _focus.requestFocus();
  }

  bool _connectionChanged(ChatController? c, AppState app) {
    final session = c?.state;
    if (session == null) return false;
    final activeScope = app.overview?.modelsScope ?? '';
    final activeProvider = app.settings?.provider ?? '';
    return (session.modelsScope.isNotEmpty && activeScope.isNotEmpty && session.modelsScope != activeScope)
        || (session.provider.isNotEmpty && activeProvider.isNotEmpty && session.provider != activeProvider);
  }

  Future<void> _pickProject() async {
    final app = context.read<AppState>();
    final path = chat?.state?.project ?? chat?.cwd ?? widget.draftCwd;
    final result = await showProjectPicker(context, app.overview, currentPath: path);
    if (result == null) return;
    final (selected, noProject) = result;
    widget.onProject(noProject ? null : selected);
  }

  Future<void> _openSessionMenu() async {
    final c = chat;
    if (c == null) return;
    await showSessionSheet(
      context,
      app: context.read<AppState>(),
      chat: c,
      onRewindDraft: (text, pictures) {
        unawaited(_recoverDraft(DraftRecovery(text: text, pictures: pictures, cause: const FormatException(''))));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(
          title: chat?.session.displayTitle ?? 'New conversation',
          subtitle: _subtitle(),
          scrolled: _scrolled,
          onMenu: widget.onMenu,
          onWorkbench: widget.onOpenWorkbench,
          onMore: _openSessionMenu,
          showMore: chat != null,
          busy: chat?.busy ?? false,
          onSettings: widget.onSettings,
        ),
        Expanded(
          child: chat == null
              ? WelcomeView(
                  projectName: pathName(widget.draftCwd ?? widget.overview?.cwd),
                  onSuggestion: (text) {
                    _composer.text = text;
                    _composer.selection = TextSelection.collapsed(offset: text.length);
                    _focus.requestFocus();
                  },
                  onProjectTap: _pickProject,
                  onSignIn: () => showProviderSheet(context, context.read<AppState>()),
                  signedIn: context.read<AppState>().overview?.ready ?? false,
                  ready: context.read<AppState>().overview?.ready ?? false,
                )
              : ListenableBuilder(
                  listenable: chat!,
                  builder: (context, _) {
                    final c = chat!;
                    if (c.loading && c.timeline.isEmpty) {
                      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                    }
                    if (c.timeline.isEmpty) {
                      return WelcomeView(
                        projectName: pathName(c.state?.project ?? c.cwd ?? widget.overview?.cwd),
                        onSuggestion: (text) {
                          _composer.text = text;
                          _composer.selection = TextSelection.collapsed(offset: text.length);
                          _focus.requestFocus();
                        },
                        onProjectTap: _pickProject,
                        onSignIn: () => showProviderSheet(context, context.read<AppState>()),
                        signedIn: context.read<AppState>().overview?.ready ?? false,
                        ready: context.read<AppState>().overview?.ready ?? false,
                      );
                    }
                    return _transcript(c);
                  },
                ),
        ),
        if (chat?.error != null)
          _ErrorBar(message: chat!.error!, onRetry: () => chat!.load()),
        ListenableBuilder(
          listenable: chat ?? _noChat,
          builder: (context, _) {
            final state = chat?.state;
            final app = context.watch<AppState>();
            final signedIn = app.overview?.ready ?? false;
            final changedConnection = _connectionChanged(chat, app);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_attachments.isNotEmpty)
                  _AttachmentStrip(
                    attachments: _attachments,
                    onRemove: (index) => setState(() => _attachments.removeAt(index)),
                  ),
                if (chat?.state != null && chat!.state!.queued.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Row(
                      children: [
                        Icon(Icons.schedule_rounded, size: 13, color: context.colors.accent),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${chat!.state!.queued.length} queued · ${chat!.state!.queued.first}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall?.copyWith(color: context.colors.muted),
                          ),
                        ),
                        TextButton(
                          onPressed: chat!.busy ? () => _sendQueuedNow(chat!, chat!.state!.queued.first) : null,
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(tr(context, 'Send now', 'Отправить'), style: context.text.labelSmall?.copyWith(color: context.colors.accent)),
                        ),
                        TextButton(
                          onPressed: () => _undoQueued(chat!, chat!.state!.queued.first),
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(tr(context, 'Undo', 'Отменить'), style: context.text.labelSmall?.copyWith(color: context.colors.muted)),
                        ),
                      ],
                    ),
                  ),
                if (chat?.timeline.suggestion != null && chat!.timeline.suggestion!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                    child: Pressable(
                      onTap: () {
                        _composer.text = chat!.timeline.suggestion!;
                        _composer.selection = TextSelection.collapsed(offset: _composer.text.length);
                        _focus.requestFocus();
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.colors.hairline, width: 0.6),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, size: 14, color: context.colors.violet),
                            const SizedBox(width: 7),
                            Expanded(child: Text(chat!.timeline.suggestion!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.colors.muted))),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (changedConnection)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                    child: Pressable(
                      onTap: widget.onNewConversationWithModel == null
                          ? null
                          : () => widget.onNewConversationWithModel!(
                              app.overview?.connection ?? 'current',
                              app.overview?.model ?? state?.model ?? '',
                              app.overview?.reasoningEffort ?? state?.effort ?? ''),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.colors.accent, width: 0.8),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.swap_horiz_rounded, size: 16, color: context.colors.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                tr(context,
                                    'Connection changed. Start a new conversation to use ${app.overview?.model ?? 'this model'}.',
                                    'Подключение изменено. Начни новый разговор на ${app.overview?.model ?? 'этой модели'}.'),
                                style: context.text.labelSmall?.copyWith(color: context.colors.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (state != null && state.questions.isNotEmpty)
                  QuestionBanner(
                    requests: state.questions,
                    onPick: (request) {
                      final current = chat;
                      if (current != null) unawaited(showQuestionSheet(context, current, request));
                    },
                  ),
                Composer(
                  controller: _composer,
                  focusNode: _focus,
                  onSend: _send,
                  onStop: () => chat?.interrupt(),
                  busy: chat?.busy ?? false,
                  model: state?.model.isNotEmpty == true ? state!.model : (widget.overview?.model ?? 'model'),
                  effort: state?.effort.isNotEmpty == true ? state!.effort : (widget.overview?.reasoningEffort ?? ''),
                  projectName: pathName(state?.project ?? chat?.cwd ?? widget.draftCwd ?? widget.overview?.cwd),
                  onModelTap: _pickModel,
                  onProjectTap: _pickProject,
                  onAttach: _openAttachmentMenu,
                  onVoice: _dictate,
                  listening: _listening,
                  enterSends: app.enterSends,
                  commands: widget.commands,
                  files: widget.files,
                  onQueryFiles: widget.onQueryFiles,
                  enabled: !_sendingDraft && signedIn && !changedConnection,
                  hint: changedConnection
                      ? tr(context, 'Start a new conversation for this connection', 'Начни новый разговор для этого подключения')
                      : signedIn
                          ? tr(context, 'Ask anything, or describe a task', 'Спроси что угодно или опиши задачу')
                          : tr(context, 'Add a model key to start', 'Добавь ключ модели'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _shareAnswer(ChatController c, AssistantEntry answer) async {
    UserEntry? question;
    for (final entry in c.timeline.entries) {
      if (identical(entry, answer)) break;
      if (entry is UserEntry) question = entry;
    }
    final content = ShareCardContent.fromConversation(
      title: c.timeline.title.isNotEmpty ? c.timeline.title : (c.state?.title ?? ''),
      question: question?.text ?? '',
      answer: answer.text,
      model: c.state?.model.isNotEmpty == true ? c.state!.model : (widget.overview?.model ?? ''),
      at: answer.at ?? DateTime.now(),
    );
    if (!mounted) return;
    await showShareCardDialog(context, content: content);
  }

  Widget _transcript(ChatController c) {
    final blocks = c.timeline.blocks();
    return Stack(
      children: [
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            itemCount: blocks.length,
            itemBuilder: (context, index) {
              final block = blocks[index];
              final last = index == blocks.length - 1;
              Widget child;
              if (block.isUser) {
                final lastUser = c.timeline.entries.whereType<UserEntry>().lastOrNull;
                child = UserMessage(
                  entry: block.user!,
                  onImage: _showPicture,
                  onQuote: () => _quote(block.user!.text),
                  onEdit: identical(lastUser, block.user) && block.user!.n != null
                      ? () => _editLast(c)
                      : null,
                );
              } else if (block.isAnswer) {
                final lastAnswer = c.timeline.entries.whereType<AssistantEntry>().lastOrNull;
                child = AssistantMessage(
                  entry: block.answer!,
                  onCopy: () {
                    Clipboard.setData(ClipboardData(text: block.answer!.text));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Copied', 'Скопировано'))));
                  },
                  onQuote: () => _quote(block.answer!.text),
                  onShare: () => _shareAnswer(c, block.answer!),
                  onSpeak: () => Voice.speak(
                    block.answer!.text,
                    locale: context.read<AppState>().voiceLocale,
                    voice: context.read<AppState>().voiceName,
                  ),
                  onRegenerate: identical(lastAnswer, block.answer)
                      ? () async {
                          try {
                            await c.regenerate();
                          } catch (e) {
                            if (e is DraftRecovery) await _recoverDraft(e);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                            }
                          }
                        }
                      : null,
                );
              } else {
                final failed = block.activity!.any((e) => e is NoteEntry && e.kind == 'turn_end' && e.data['status'] == 'error');
                final lastUser = c.timeline.entries.whereType<UserEntry>().where((e) => e.n != null).lastOrNull;
                child = ActivityBlock(
                  entries: block.activity!,
                  live: last && c.busy,
                  onRetry: failed && last && !c.busy && lastUser != null ? () => _retryTurn(c) : null,
                );
              }
              return FadeSlideIn(index: index, child: child);
            },
          ),
        ),
        Positioned(
          right: 16,
          bottom: 10,
          child: AnimatedScale(
            scale: _stick ? 0 : 1,
            duration: AppMotion.of(context, AppMotion.fast),
            child: IgnorePointer(
              ignoring: _stick,
              child: Pressable(
                onTap: () {
                  _stick = true;
                  _toBottom(force: true);
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.colors.hairline),
                    boxShadow: [BoxShadow(color: context.colors.shadow, blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: Icon(Icons.arrow_downward_rounded, size: 17, color: context.colors.muted),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _subtitle() {
    final state = chat?.state;
    if (state == null) return pathName(widget.draftCwd ?? widget.overview?.cwd);
    final parts = <String>[
      if (state.model.isNotEmpty) state.model,
      if (state.project != null) pathName(state.project),
      if (chat!.busy) 'working',
    ];
    return parts.join(' · ');
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.subtitle,
    required this.scrolled,
    required this.onMenu,
    required this.onWorkbench,
    required this.onMore,
    required this.showMore,
    required this.busy,
    required this.onSettings,
  });

  final String title;
  final String subtitle;
  final bool scrolled;
  final VoidCallback onMenu;
  final VoidCallback onWorkbench;
  final VoidCallback onMore;
  final bool showMore;
  final bool busy;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      decoration: BoxDecoration(
        color: scrolled ? p.bg.withOpacity(0.94) : p.bg,
        border: Border(bottom: BorderSide(color: scrolled ? p.hairline : Colors.transparent, width: 0.7)),
      ),
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: SizedBox(
        height: 54,
        child: Row(
          children: [
            IconButton(
              onPressed: onMenu,
              icon: const Icon(Icons.segment_rounded, size: 21),
              tooltip: tr(context, 'Conversations', 'Разговоры'),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 15.5),
                        ),
                      ),
                      if (busy) ...[
                        const SizedBox(width: 7),
                        SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.7, color: p.accent)),
                      ],
                    ],
                  ),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 10.5)),
                ],
              ),
            ),
            IconButton(
              onPressed: onWorkbench,
              tooltip: tr(context, 'Workbench', 'Workbench'),
              icon: const Icon(Icons.view_sidebar_outlined, size: 20),
            ),
            if (showMore)
              IconButton(
                onPressed: onMore,
                tooltip: tr(context, 'Conversation', 'Разговор'),
                icon: const Icon(Icons.more_horiz_rounded, size: 21),
              )
            else
              IconButton(
                onPressed: onSettings,
                tooltip: tr(context, 'Settings', 'Настройки'),
                icon: const Icon(Icons.settings_outlined, size: 20),
              ),
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }
}

class _Attachment {
  _Attachment(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

class _AttachmentStrip extends StatelessWidget {
  const _AttachmentStrip({required this.attachments, required this.onRemove});
  final List<_Attachment> attachments;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: attachments.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final item = attachments[index];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(item.bytes, width: 52, height: 52, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: -3,
                        top: -3,
                        child: GestureDetector(
                          onTap: () => onRemove(index),
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
                            child: Icon(Icons.close_rounded, size: 12, color: p.bg),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  const _ErrorBar({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 2),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: p.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.danger.withOpacity(0.2), width: 0.6),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 14, color: p.danger),
          const SizedBox(width: 7),
          Expanded(child: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.danger))),
          TextButton(onPressed: onRetry, child: Text(tr(context, 'Retry', 'Повторить'))),
        ],
      ),
    );
  }
}
