import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/brand.dart';
import '../common/pressable.dart';
import '../common/status_dot.dart';

class SessionDrawer extends StatelessWidget {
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
                    onPressed: onSettings,
                    tooltip: tr(context, 'Settings', 'Настройки'),
                    icon: const Icon(Icons.settings_outlined, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
              child: Pressable(
                onTap: () => onNew(),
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
            _DrawerRow(icon: Icons.search_rounded, label: tr(context, 'Search', 'Поиск'), onTap: onSearch),
            _DrawerRow(icon: Icons.monitor_heart_outlined, label: tr(context, 'Activity', 'Активность'), onTap: onActivity, trailing: _runningCount(overview)),
            _DrawerRow(icon: Icons.insights_outlined, label: tr(context, 'Usage', 'Расход'), onTap: onUsage),
            const SizedBox(height: 8),
            Divider(color: p.hairline, height: 1),
            Expanded(
              child: overview == null
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
                      children: [
                        if (overview.pinned.isNotEmpty) ...[
                          _SectionLabel(label: tr(context, 'Pinned', 'Закреплённые')),
                          ...overview.pinned.map((s) => _SessionTile(session: s, active: s.id == activeId, onTap: () => onOpen(s))),
                          const SizedBox(height: 14),
                        ],
                        if (overview.noProject.sessions.isNotEmpty) ...[
                          _SectionLabel(label: tr(context, 'Conversations', 'Разговоры')),
                          ...overview.noProject.sessions.map((s) => _SessionTile(session: s, active: s.id == activeId, onTap: () => onOpen(s))),
                          const SizedBox(height: 14),
                        ],
                        ...overview.projects.where((p) => p.sessions.isNotEmpty).map((project) {
                          return _ProjectSection(project: project, activeId: activeId, onOpen: onOpen, onNewIn: (path) => onNew(cwd: path));
                        }),
                        if (overview.projects.every((p) => p.sessions.isEmpty) && overview.noProject.sessions.isEmpty && overview.pinned.isEmpty)
                          _EmptyDrawer(onNew: () => onNew()),
                        const SizedBox(height: 8),
                        _DrawerFooter(onEngine: onEngine, onSettings: onSettings, engineRunning: state.runtime.running, version: state.appVersion.isNotEmpty ? state.appVersion : (state.runtime.version ?? overview.version)),
                      ],
                    ),
            ),
          ],
        ),
      ),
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
  const _ProjectSection({required this.project, required this.activeId, required this.onOpen, required this.onNewIn});
  final ProjectGroup project;
  final String? activeId;
  final ValueChanged<SessionRow> onOpen;
  final ValueChanged<String> onNewIn;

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
                  child: _SessionTile(session: s, active: s.id == widget.activeId, onTap: () => widget.onOpen(s)),
                )),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.active, required this.onTap});
  final SessionRow session;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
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
            if (session.busy)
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
