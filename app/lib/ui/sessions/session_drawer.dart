import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/export_zip.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/brand.dart';
import '../common/pressable.dart';
import '../common/status_dot.dart';

class SessionDrawer extends StatefulWidget {
  const SessionDrawer({
    super.key,
    required this.state,
    required this.activeId,
    required this.onNew,
    required this.onOpen,
    required this.onSearch,
    required this.onActivity,
    required this.onUsage,
    required this.onSettings,
    required this.onEngine,
    this.onSessionRemoved,
  });

  final AppState state;
  final String? activeId;
  final void Function({String? cwd, bool noProject}) onNew;
  final ValueChanged<SessionRow> onOpen;
  final VoidCallback onSearch;
  final VoidCallback onActivity;
  final VoidCallback onUsage;
  final VoidCallback onSettings;
  final VoidCallback onEngine;
  final ValueChanged<String>? onSessionRemoved;

  @override
  State<SessionDrawer> createState() => _SessionDrawerState();
}

class _SessionDrawerState extends State<SessionDrawer> {
  String _filter = 'all';
  bool _selecting = false;
  bool _busy = false;
  final Set<String> _selected = {};

  AppState get state => widget.state;
  String? get activeId => widget.activeId;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(covariant SessionDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state, widget.state)) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final visible = _visibleIds(state.overview);
    if (!_selected.any((id) => !visible.contains(id))) return;
    setState(() {
      _selected.removeWhere((id) => !visible.contains(id));
      if (_selected.isEmpty) _selecting = false;
    });
  }

  List<SessionRow> _visible(List<SessionRow> rows) =>
      switch (_filter) {
        'running' => rows.where((s) => s.busy).toList(),
        'waiting' => rows.where((s) => s.questionCount > 0).toList(),
        _ => rows,
      };

  Set<String> _visibleIds(Overview? overview) {
    if (overview == null) return const {};
    final rows = [
      ...overview.pinned,
      ...overview.noProject.sessions,
      ...overview.projects.expand((project) => project.sessions),
    ];
    return _visible(rows).map((session) => session.id).toSet();
  }

  Set<String> _selectedNow() => _selected.where(_visibleIds(state.overview).contains).toSet();

  List<SessionRow> _allRows() {
    final overview = state.overview;
    if (overview == null) return const [];
    return overview.allSessions;
  }

  void _pruneSelection() {
    final visible = _visibleIds(state.overview);
    _selected.removeWhere((id) => !visible.contains(id));
    if (_selected.isEmpty) _selecting = false;
  }

  void _toggleSelected(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _clearSelection() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _archiveSelected() async {
    final ids = _selectedNow().toList();
    if (ids.isEmpty) {
      _clearSelection();
      return;
    }
    await _run(() async {
      try {
        await state.archiveSessions(ids, onRemoved: (id) {
          widget.onSessionRemoved?.call(id);
          if (mounted) setState(() => _selected.remove(id));
        });
      } finally {
        if (mounted) _clearSelection();
      }
    });
  }

  Future<void> _deleteSelected() async {
    final ids = _selectedNow().toList();
    if (ids.isEmpty) {
      _clearSelection();
      return;
    }
    final p = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Delete ${ids.length} conversations?', 'Удалить разговоров: ${ids.length}?'), style: context.text.headlineSmall),
        content: Text(
          tr(context,
              'The conversations move to the trash. Files they changed stay in the projects.',
              'Разговоры переедут в корзину. Изменённые файлы останутся в проектах.'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
            child: Text(tr(context, 'Delete', 'Удалить')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      try {
        await state.deleteSessions(ids, onRemoved: (id) {
          widget.onSessionRemoved?.call(id);
          if (mounted) setState(() => _selected.remove(id));
        });
      } finally {
        if (mounted) _clearSelection();
      }
    });
  }

  Future<void> _pinSelected(bool pinned) async {
    final ids = _selectedNow().toList();
    if (ids.isEmpty) {
      _clearSelection();
      return;
    }
    await _run(() async {
      try {
        await state.pinSessions(ids, pinned);
      } finally {
        if (mounted) _clearSelection();
      }
    });
  }

  Future<void> _exportSelected() async {
    final ids = _selectedNow();
    final rows = _allRows().where((row) => ids.contains(row.id)).toList();
    if (rows.isEmpty) {
      _clearSelection();
      return;
    }
    final api = state.api;
    if (api == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Freehand is not connected', 'Freehand не подключён'))));
      }
      return;
    }
    final subject = tr(context, 'Freehand conversations', 'Разговоры Freehand');
    await _run(() async {
      final exports = <ChatExport>[];
      for (final row in rows) {
        final markdown = await api.exportMarkdown(row.id);
        final html = await api.exportHtml(row.id);
        exports.add(ChatExport(title: row.displayTitle, markdown: markdown, html: html));
      }
      final zip = buildChatHistoryZip(exports);
      await Share.shareXFiles(
        [XFile.fromData(zip, name: 'freehand-chats.zip', mimeType: 'application/zip')],
        subject: subject,
      );
      if (mounted) _clearSelection();
    });
  }

  Future<void> _handleBatchMenu(String value) async {
    if (value == 'export') {
      await _exportSelected();
    } else {
      await _pinSelected(value == 'pin');
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sessionMenu(SessionRow session) async {
    final p = context.colors;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      session.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.headlineSmall,
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            ListTile(
              leading: Icon(session.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 20),
              title: Text(tr(context, session.pinned ? 'Unpin' : 'Pin', session.pinned ? 'Открепить' : 'Закрепить')),
              onTap: () => Navigator.pop(context, 'pin'),
            ),
            ListTile(
              leading: const Icon(Icons.checklist_rounded, size: 20),
              title: Text(tr(context, 'Select', 'Выбрать')),
              onTap: () => Navigator.pop(context, 'select'),
            ),
            ListTile(
              leading: const Icon(Icons.archive_outlined, size: 20),
              title: Text(tr(context, 'Archive', 'В архив')),
              onTap: () => Navigator.pop(context, 'archive'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, size: 20, color: p.danger),
              title: Text(tr(context, 'Delete', 'Удалить'), style: TextStyle(color: p.danger)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'pin':
        await _run(() async {
          await state.pinSession(session, !session.pinned);
        });
      case 'select':
        setState(() {
          _selecting = true;
          _selected.add(session.id);
        });
      case 'archive':
        await _run(() async {
          await state.archiveSession(session.id);
          widget.onSessionRemoved?.call(session.id);
        });
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: p.bg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text(tr(context, 'Delete this conversation?', 'Удалить этот разговор?'), style: context.text.headlineSmall),
            content: Text(
              tr(context,
                  'The conversation moves to the trash. Files it changed stay in the project.',
                  'Разговор переедет в корзину. Изменённые файлы останутся в проекте.'),
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
                child: Text(tr(context, 'Delete', 'Удалить')),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await _run(() async {
            await state.deleteSession(session.id);
            widget.onSessionRemoved?.call(session.id);
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final overview = state.overview;
    final width = MediaQuery.sizeOf(context).width;
    return Drawer(
      width: width > 420 ? 336 : width * 0.88,
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.only(topRight: Radius.circular(24), bottomRight: Radius.circular(24))),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              child: Row(
                children: [
                  const BrandLockup(markSize: 22, fontSize: 23),
                  const Spacer(),
                  IconButton(
                    onPressed: widget.onSettings,
                    tooltip: tr(context, 'Settings', 'Настройки'),
                    icon: const Icon(Icons.settings_outlined, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
              child: Pressable(
                onTap: () => widget.onNew(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Icon(Icons.add_rounded, size: 18, color: p.bg),
                      const SizedBox(width: 9),
                      Text(tr(context, 'New conversation', 'Новый разговор'), style: context.text.bodyMedium?.copyWith(color: p.bg, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
            _DrawerRow(icon: Icons.search_rounded, label: tr(context, 'Search', 'Поиск'), onTap: widget.onSearch),
            _DrawerRow(icon: Icons.monitor_heart_outlined, label: tr(context, 'Activity', 'Активность'), onTap: widget.onActivity, trailing: _runningCount(overview)),
            _DrawerRow(icon: Icons.insights_outlined, label: tr(context, 'Usage', 'Расход'), onTap: widget.onUsage),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Row(
                children: [
                  _FilterPill(
                    label: tr(context, 'All', 'Все'),
                    selected: _filter == 'all',
                    onTap: () => setState(() {
                      _filter = 'all';
                      _pruneSelection();
                    }),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: tr(context, 'Running', 'Работают'),
                    selected: _filter == 'running',
                    onTap: () => setState(() {
                      _filter = 'running';
                      _pruneSelection();
                    }),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: tr(context, 'Waiting', 'Ждут'),
                    selected: _filter == 'waiting',
                    onTap: () => setState(() {
                      _filter = 'waiting';
                      _pruneSelection();
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Divider(color: p.hairline, height: 1),
            Expanded(
              child: overview == null
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
                      children: [
                        if (_visible(overview.pinned).isNotEmpty) ...[
                          _SectionLabel(label: tr(context, 'Pinned', 'Закреплённые')),
                          ..._visible(overview.pinned).map(_tile),
                          const SizedBox(height: 14),
                        ],
                        if (_visible(overview.noProject.sessions).isNotEmpty) ...[
                          _SectionLabel(label: tr(context, 'Conversations', 'Разговоры')),
                          ..._visible(overview.noProject.sessions).map(_tile),
                          const SizedBox(height: 14),
                        ],
                        ...overview.projects.where((p) => _visible(p.sessions).isNotEmpty).map((project) {
                          final visible = _visible(project.sessions);
                          return _ProjectSection(
                            project: ProjectGroup(
                              path: project.path,
                              name: project.name,
                              sessions: visible,
                              missing: project.missing,
                              count: project.count,
                              archived: project.archived,
                            ),
                            activeId: activeId,
                            onOpen: widget.onOpen,
                            onNewIn: (path) => widget.onNew(cwd: path),
                            onLongPress: _sessionMenu,
                            selecting: _selecting,
                            selectedIds: _selected,
                            onToggle: _toggleSelected,
                          );
                        }),
                        if (overview.projects.every((p) => _visible(p.sessions).isEmpty) &&
                            _visible(overview.noProject.sessions).isEmpty &&
                            _visible(overview.pinned).isEmpty)
                          _EmptyDrawer(onNew: () => widget.onNew()),
                        const SizedBox(height: 8),
                        _DrawerFooter(onEngine: widget.onEngine, onSettings: widget.onSettings, engineRunning: state.runtime.running, version: state.appVersion.isNotEmpty ? state.appVersion : (state.runtime.version ?? overview.version)),
                      ],
                    ),
            ),
            if (_selecting)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.hairline))),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: tr(context, 'Cancel selection', 'Отменить выбор'),
                      onPressed: _clearSelection,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 19),
                    ),
                    Expanded(
                      child: Text(
                        tr(context, '${_selected.length} selected', 'Выбрано: ${_selected.length}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: p.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy || _selected.isEmpty ? null : _archiveSelected,
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(tr(context, 'Archive', 'В архив')),
                    ),
                    PopupMenuButton<String>(
                      enabled: !_busy && _selected.isNotEmpty,
                      tooltip: tr(context, 'More batch actions', 'Ещё действия'),
                      icon: const Icon(Icons.more_horiz_rounded, size: 19),
                      onSelected: (value) => unawaited(_handleBatchMenu(value)),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'pin',
                          child: Text(tr(context, 'Pin selected', 'Закрепить выбранные')),
                        ),
                        PopupMenuItem(
                          value: 'unpin',
                          child: Text(tr(context, 'Unpin selected', 'Открепить выбранные')),
                        ),
                        PopupMenuItem(
                          value: 'export',
                          child: Text(tr(context, 'Export selected (ZIP)', 'Экспорт выбранных (ZIP)')),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: _busy || _selected.isEmpty ? null : _deleteSelected,
                      style: TextButton.styleFrom(
                        foregroundColor: p.danger,
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(tr(context, 'Delete', 'Удалить')),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(SessionRow s) {
    return _SessionTile(
      session: s,
      active: s.id == activeId,
      selecting: _selecting,
      selected: _selected.contains(s.id),
      onTap: () => _selecting ? _toggleSelected(s.id) : widget.onOpen(s),
      onLongPress: () => _selecting ? _toggleSelected(s.id) : _sessionMenu(s),
    );
  }

  String? _runningCount(Overview? overview) {
    final count = overview?.allSessions.where((s) => s.busy).length ?? 0;
    return count > 0 ? '$count' : null;
  }
}

class _DrawerRow extends StatelessWidget {
  const _DrawerRow({required this.icon, required this.label, this.onTap, this.trailing});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 18, color: p.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w500))),
            if (trailing != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                child: Text(trailing!, style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 8, 6),
      child: Row(
        children: [
          Text(label.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.colors.faint, letterSpacing: 0.8, fontSize: 9.5)),
        ],
      ),
    );
  }
}

class _ProjectSection extends StatefulWidget {
  const _ProjectSection({
    required this.project,
    required this.activeId,
    required this.onOpen,
    required this.onNewIn,
    required this.onLongPress,
    this.selecting = false,
    this.selectedIds = const {},
    this.onToggle,
  });
  final ProjectGroup project;
  final String? activeId;
  final ValueChanged<SessionRow> onOpen;
  final ValueChanged<String> onNewIn;
  final ValueChanged<SessionRow> onLongPress;
  final bool selecting;
  final Set<String> selectedIds;
  final ValueChanged<String>? onToggle;

  @override
  State<_ProjectSection> createState() => _ProjectSectionState();
}

class _ProjectSectionState extends State<_ProjectSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final project = widget.project;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              child: Row(
                children: [
                  Icon(_open ? Icons.folder_open_rounded : Icons.folder_outlined, size: 14, color: p.faint),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium?.copyWith(color: p.muted, fontWeight: FontWeight.w700, fontSize: 11.5),
                    ),
                  ),
                  if (project.path != null)
                    IconButton(
                      onPressed: () => widget.onNewIn(project.path!),
                      tooltip: tr(context, 'New conversation here', 'Новый разговор здесь'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      color: p.faint,
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
            ),
          ),
          if (_open)
            ...project.sessions.map((s) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _SessionTile(
                    session: s,
                    active: s.id == widget.activeId,
                    selecting: widget.selecting,
                    selected: widget.selectedIds.contains(s.id),
                    onTap: () => widget.selecting ? widget.onToggle?.call(s.id) : widget.onOpen(s),
                    onLongPress: () => widget.selecting ? widget.onToggle?.call(s.id) : widget.onLongPress(s),
                  ),
                )),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.active, required this.onTap, this.onLongPress, this.selecting = false, this.selected = false});
  final SessionRow session;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
        margin: const EdgeInsets.only(bottom: 1),
        decoration: BoxDecoration(
          color: active ? p.surfaceAlt : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            if (selecting)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: selected ? p.accent : p.faint,
                ),
              )
            else if (session.busy)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: StatusDot(color: p.accent, size: 5, pulse: true),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: active ? p.ink : p.ink.withOpacity(0.82),
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12.8,
                    ),
                  ),
                  if (session.line.isNotEmpty)
                    Text(session.line, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 10.5)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (session.questionCount > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.help_outline_rounded, size: 10, color: p.accent),
                      const SizedBox(width: 2),
                      Text(
                        '${session.questionCount}',
                        style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w800, fontSize: 9.5),
                      ),
                    ],
                  ),
                ),
              ),
            Text(
              relativeTime(session.asked ?? session.updated),
              style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? p.ink : p.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: context.text.labelSmall?.copyWith(
            color: selected ? p.bg : p.muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _EmptyDrawer extends StatelessWidget {
  const _EmptyDrawer({required this.onNew});
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 30, 10, 10),
      child: Column(
        children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 22, color: p.faint),
          const SizedBox(height: 10),
          Text(tr(context, 'No conversations yet', 'Разговоров пока нет'), style: context.text.bodySmall?.copyWith(color: p.muted)),
          const SizedBox(height: 4),
          TextButton(onPressed: onNew, child: Text(tr(context, 'Start one', 'Начать'))),
        ],
      ),
    );
  }
}

class _DrawerFooter extends StatelessWidget {
  const _DrawerFooter({required this.onEngine, required this.onSettings, required this.engineRunning, required this.version});
  final VoidCallback onEngine;
  final VoidCallback onSettings;
  final bool engineRunning;
  final String version;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      children: [
        Divider(color: p.hairline, height: 18),
        Pressable(
          onTap: onEngine,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surface.withOpacity(0.6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.hairline, width: 0.6),
            ),
            child: Row(
              children: [
                StatusDot(color: engineRunning ? p.success : p.faint, size: 6, pulse: engineRunning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    engineRunning ? tr(context, 'Freehand · running on this phone', 'Freehand · работает на телефоне') : tr(context, 'Freehand · stopped', 'Freehand · остановлен'),
                    style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 10.5),
                  ),
                ),
                Text('v$version', style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            TextButton.icon(
              onPressed: onSettings,
              icon: const Icon(Icons.settings_outlined, size: 15),
              label: Text(tr(context, 'Settings', 'Настройки')),
              style: TextButton.styleFrom(foregroundColor: p.muted),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text('AGPL-3.0', style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9)),
            ),
          ],
        ),
      ],
    );
  }
}
