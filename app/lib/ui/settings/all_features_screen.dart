import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../common/pressable.dart';
import '../workbench/workbench_sheet.dart';
import 'connections_screen.dart';
import 'limits_screen.dart';
import 'mcp_screen.dart';
import 'skills_screen.dart';
import 'trash_screen.dart';
import 'workspaces_screen.dart';

class AllFeaturesScreen extends StatelessWidget {
  const AllFeaturesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final active = app.activeChat;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'All features', 'Все функции')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (active != null)
            _Section(title: tr(context, 'Current conversation', 'Текущий разговор'), children: [
              _Card(
                icon: Icons.view_sidebar_outlined,
                title: tr(context, 'Workbench', 'Workbench'),
                subtitle: tr(context, 'Files, images, changes, git and terminal', 'Файлы, картинки, изменения, git и терминал'),
                onTap: () => showWorkbenchSheet(context, chat: active),
              ),
            ]),
          _Section(title: tr(context, 'Models', 'Модели'), children: [
            _Card(icon: Icons.hub_outlined, title: tr(context, 'Connections', 'Подключения'), subtitle: tr(context, 'Providers, keys and their models', 'Провайдеры, ключи и модели'), onTap: () => _open(context, const ConnectionsScreen())),
            _Card(icon: Icons.speed_outlined, title: tr(context, 'Plan limits', 'Лимиты тарифа'), subtitle: tr(context, 'Provider quotas and OpenCode Go usage', 'Квоты и расход OpenCode Go'), onTap: () => _open(context, const LimitsScreen())),
          ]),
          _Section(title: tr(context, 'Agent', 'Агент'), children: [
            _Card(icon: Icons.extension_outlined, title: tr(context, 'Skills', 'Скиллы'), subtitle: tr(context, 'Instructions the agent can load', 'Инструкции агента'), onTap: () => _open(context, const SkillsScreen())),
            _Card(icon: Icons.cable_rounded, title: 'MCP', subtitle: tr(context, 'Tools from MCP servers', 'Инструменты MCP-серверов'), onTap: () => _open(context, const McpScreen())),
          ]),
          _Section(title: tr(context, 'Workspace and data', 'Данные'), children: [
            _Card(icon: Icons.workspaces_outline, title: tr(context, 'Workspaces', 'Workspaces'), subtitle: tr(context, 'Temporary worktrees and space', 'Worktree и место'), onTap: () => _open(context, const WorkspacesScreen())),
            _Card(icon: Icons.delete_outline_rounded, title: tr(context, 'Trash', 'Корзина'), subtitle: tr(context, 'Restore or purge chats', 'Восстановить или удалить'), onTap: () => _open(context, const TrashScreen())),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(tr(context, 'Files, terminal and git live in the conversation workbench.', 'Файлы, терминал и git — в workbench разговора.'),
                style: context.text.labelSmall?.copyWith(color: context.colors.faint, height: 1.5)),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(title, style: context.text.labelSmall?.copyWith(color: context.colors.muted, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
        ),
        Container(
          decoration: BoxDecoration(color: context.colors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.colors.hairline, width: 0.7)),
          child: Column(children: children),
        ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 18, color: p.accent)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint)),
          ])),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.faint),
        ]),
      ),
    );
  }
}
