import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../common/pressable.dart';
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
      _Entry(Icons.extension_outlined, tr(context, 'Skills', 'Скиллы'), tr(context, 'Instructions the agent can load', 'Инструкции агента'), const SkillsScreen()),
      _Entry(Icons.cable_rounded, 'MCP', tr(context, 'Tools from MCP servers', 'Инструменты MCP'), const McpScreen()),
      _Entry(Icons.workspaces_outline, tr(context, 'Workspaces', 'Workspaces'), tr(context, 'Temporary worktrees and disk space', 'Worktree и место'), const WorkspacesScreen()),
      _Entry(Icons.delete_outline_rounded, tr(context, 'Trash', 'Корзина'), tr(context, 'Restore or purge conversations', 'Восстановить или удалить'), const TrashScreen()),
      _Entry(Icons.inventory_2_outlined, tr(context, 'Archived', 'Архив'), tr(context, 'Archived conversations', 'Архивные разговоры'), const ArchivedScreen()),
      _Entry(Icons.apps_rounded, tr(context, 'All features', 'Все функции'), tr(context, 'Every screen in one place', 'Все экраны в одном месте'), const AllFeaturesScreen()),
      _Entry.target(Icons.brightness_6_outlined, 'Theme', 'Тема', 'Light, dark or system', 'Светлая, тёмная или системная', 'theme'),
      _Entry.target(Icons.palette_outlined, 'Accent', 'Акцент', 'Brush accent colour', 'Цвет кисти', 'accent'),
      _Entry.target(Icons.language_rounded, 'Language', 'Язык', 'Interface language', 'Язык интерфейса', 'language'),
      _Entry.target(Icons.format_size_rounded, 'Chat text size', 'Размер текста в чате', 'Scale conversation text', 'Масштаб текста чата', 'text_size'),
      _Entry.target(Icons.keyboard_alt_outlined, 'Send with hardware Enter', 'Отправлять по Enter на клавиатуре', 'Shift+Enter adds a line break', 'Shift+Enter — перенос строки', 'enter_sends'),
      _Entry.target(Icons.psychology_outlined, 'Show reasoning', 'Показывать рассуждения', 'Thinking notes', 'Заметки размышлений', 'thinking'),
      _Entry.target(Icons.task_alt_rounded, 'Turn finished', 'Ход завершён', 'Notifications', 'Уведомления', 'notify_finished'),
      _Entry.target(Icons.error_outline_rounded, 'Errors and stops', 'Ошибки и остановки', 'Failure notifications', 'Уведомления об ошибках', 'notify_failed'),
      _Entry.target(Icons.record_voice_over_outlined, 'Read aloud language', 'Язык озвучивания', 'TTS language', 'Язык TTS', 'voice_locale'),
      _Entry.target(Icons.speaker_outlined, 'Reading voice', 'Голос озвучивания', 'System TTS voice', 'Системный голос TTS', 'voice'),
      _Entry.target(Icons.offline_pin_outlined, 'Prefer on-device recognition', 'Предпочитать распознавание на устройстве', 'Offline speech', 'Офлайн-распознавание', 'voice_offline'),
      _Entry.target(Icons.hearing_outlined, 'Recognition service', 'Сервис распознавания', 'Android speech service', 'Сервис распознавания Android', 'voice_service'),
      _Entry.target(Icons.key_rounded, 'Models & keys', 'Модели и ключи', 'Providers and keys', 'Провайдеры и ключи', 'models'),
      _Entry.target(Icons.dns_outlined, 'Provider connections', 'Подключения провайдеров', 'Ollama, LM Studio, Azure, gateways', 'Ollama, LM Studio, Azure, шлюзы', 'connections'),
      _Entry.target(Icons.speed_outlined, 'Plan limits', 'Лимиты тарифа', 'Provider quotas', 'Квоты провайдера', 'limits'),
      _Entry.target(Icons.restart_alt_rounded, 'Reset Linux runtime', 'Сбросить Linux-среду', 'Reinstall Ubuntu, Python, PRoot', 'Переустановить Ubuntu, Python, PRoot', 'reset_runtime'),
      _Entry.target(Icons.delete_forever_outlined, 'Delete local data', 'Удалить локальные данные', 'Runtime, conversations, keys, projects', 'Среда, разговоры, ключи, проекты', 'delete_data'),
      _Entry.target(Icons.receipt_long_outlined, 'Engine logs', 'Логи движка', 'Runtime log file', 'Лог среды', 'logs'),
      _Entry.target(Icons.bug_report_outlined, 'Diagnostics', 'Диагностика', 'Redacted ZIP and local analysis', 'Очищенный ZIP и локальный разбор', 'diagnostics'),
      _Entry.target(Icons.sd_card_outlined, 'Phone files at /sdcard', 'Файлы телефона в /sdcard', 'Storage access', 'Доступ к файлам телефона', 'phone_storage'),
      _Entry.target(Icons.system_update_alt_rounded, 'Check for updates', 'Проверить обновления', 'Latest GitHub release', 'Последний релиз на GitHub', 'updates'),
    ].where((e) => query.isEmpty || e.searchText(context).toLowerCase().contains(query)).toList();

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
            onTap: () {
              if (e.target != null) {
                Navigator.pop(context, e.target);
              } else {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => e.screen!));
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Icon(e.icon, size: 19, color: p.accent),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title(context), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(e.subtitle(context), style: context.text.labelSmall?.copyWith(color: p.faint)),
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
  _Entry(this.icon, String title, String subtitle, this.screen)
      : titleEn = title,
        titleRu = title,
        subtitleEn = subtitle,
        subtitleRu = subtitle,
        target = null;
  _Entry.target(this.icon, this.titleEn, this.titleRu, this.subtitleEn, this.subtitleRu, this.target) : screen = null;
  final IconData icon;
  final String titleEn;
  final String titleRu;
  final String subtitleEn;
  final String subtitleRu;
  final Widget? screen;
  final String? target;

  String title(BuildContext context) => tr(context, titleEn, titleRu);
  String subtitle(BuildContext context) => tr(context, subtitleEn, subtitleRu);
  String searchText(BuildContext context) => '${title(context)} ${subtitle(context)} $titleEn $titleRu $subtitleEn $subtitleRu';
}
