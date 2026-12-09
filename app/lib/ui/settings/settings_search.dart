import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../common/pressable.dart';
import 'advanced_screen.dart';
import 'all_features_screen.dart';
import 'archived_screen.dart';
import 'connections_screen.dart';
import 'limits_screen.dart';
import 'mcp_screen.dart';
import 'skills_screen.dart';
import 'trash_screen.dart';
import 'workspaces_screen.dart';

class SettingsSearchScreen extends StatefulWidget {
  const SettingsSearchScreen({super.key});

  @override
  State<SettingsSearchScreen> createState() => _SettingsSearchScreenState();
}

class _SettingsSearchScreenState extends State<SettingsSearchScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final query = _search.text.trim().toLowerCase();
    final entries = <_Entry>[
      _Entry(Icons.hub_outlined, tr(context, 'Connections', 'Подключения'), tr(context, 'Providers, keys and models', 'Провайдеры, ключи и модели'), const ConnectionsScreen()),
      _Entry(Icons.speed_outlined, tr(context, 'Plan limits', 'Лимиты тарифа'), tr(context, 'Provider quotas, OpenCode Go usage', 'Квоты и расход OpenCode Go'), const LimitsScreen()),
      _Entry(Icons.tune_rounded, tr(context, 'New conversation defaults', 'Новый разговор по умолчанию'), tr(context, 'Default model and effort', 'Модель и effort по умолчанию'), const AdvancedScreen()),
      _Entry(Icons.extension_outlined, tr(context, 'Skills', 'Скиллы'), tr(context, 'Instructions the agent can load', 'Инструкции агента'), const SkillsScreen()),
      _Entry(Icons.cable_rounded, 'MCP', tr(context, 'Tools from MCP servers', 'Инструменты MCP'), const McpScreen()),
      _Entry(Icons.workspaces_outline, tr(context, 'Workspaces', 'Workspaces'), tr(context, 'Temporary worktrees and disk space', 'Worktree и место'), const WorkspacesScreen()),
      _Entry(Icons.delete_outline_rounded, tr(context, 'Trash', 'Корзина'), tr(context, 'Restore or purge conversations', 'Восстановить или удалить'), const TrashScreen()),
      _Entry(Icons.inventory_2_outlined, tr(context, 'Archived', 'Архив'), tr(context, 'Archived conversations', 'Архивные разговоры'), const ArchivedScreen()),
      _Entry(Icons.apps_rounded, tr(context, 'All features', 'Все функции'), tr(context, 'Every screen in one place', 'Все экраны в одном месте'), const AllFeaturesScreen()),
    ].where((e) => query.isEmpty || e.title.toLowerCase().contains(query) || e.subtitle.toLowerCase().contains(query)).toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _search,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr(context, 'Search settings', 'Поиск настроек'), border: InputBorder.none),
        ),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: entries.length,
        separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
        itemBuilder: (context, index) {
          final e = entries[index];
          return Pressable(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => e.screen)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Icon(e.icon, size: 19, color: p.accent),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(e.subtitle, style: context.text.labelSmall?.copyWith(color: p.faint)),
                ])),
                Icon(Icons.chevron_right_rounded, size: 18, color: p.faint),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _Entry {
  const _Entry(this.icon, this.title, this.subtitle, this.screen);
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget screen;
}
