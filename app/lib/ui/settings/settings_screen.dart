import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'all_features_screen.dart';
import 'settings_search.dart';
import 'connections_screen.dart';
import 'limits_screen.dart';
import 'archived_screen.dart';
import 'trash_screen.dart';
import 'workspaces_screen.dart';
import 'mcp_screen.dart';
import 'skills_screen.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/runtime.dart';
import '../../state/app_state.dart';
import '../chat/provider_sheet.dart';
import '../common/brand.dart';
import '../common/connect_server_sheet.dart';
import '../common/section.dart';
import '../common/status_dot.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = context.colors;
    final settings = app.settings;
    final runtime = app.runtime;
    final account = settings?.credentials.where((c) => c.present).toList() ?? const [];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 2),
                  Text(tr(context, 'Settings', 'Настройки'), style: context.text.headlineMedium),
                  const Spacer(),
                  IconButton(
                    tooltip: tr(context, 'Search settings', 'Поиск настроек'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsSearchScreen())),
                    icon: const Icon(Icons.search_rounded, size: 20),
                  ),
                  const BrushMark(size: 19),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                children: [
                  _OverviewCard(
                    running: runtime.running,
                    phase: runtime.phase,
                    version: app.appVersion.isNotEmpty ? app.appVersion : (runtime.version ?? ''),
                    account: account.isEmpty ? 'No model connected' : account.map((c) => c.label).join(', '),
                    onTap: () => showProviderSheet(context, app),
                  ),
                  const SizedBox(height: 24),
                  SettingsSection(
                    title: tr(context, 'AI', 'ИИ'),
                    children: [
                      SettingsRow(
                        icon: Icons.apps_rounded,
                        title: tr(context, 'All features', 'Все функции'),
                        subtitle: tr(context, 'Every screen in one place', 'Все экраны в одном месте'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AllFeaturesScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.key_rounded,
                        title: tr(context, 'Models & keys', 'Модели и ключи'),
                        subtitle: account.isEmpty
                            ? tr(context, 'Connect OpenAI, Anthropic, OpenRouter…', 'Подключи OpenAI, Anthropic, OpenRouter…')
                            : tr(context, '${account.length} connected', 'Подключено: ${account.length}'),
                        onTap: () => showProviderSheet(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.dns_outlined,
                        title: tr(context, 'Provider connections', 'Подключения провайдеров'),
                        subtitle: tr(context, 'Ollama, LM Studio, Azure, gateways…', 'Ollama, LM Studio, Azure, шлюзы…'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConnectionsScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.speed_outlined,
                        title: tr(context, 'Plan limits', 'Лимиты тарифа'),
                        subtitle: tr(context, 'Quota reported by the provider', 'Квота от провайдера'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LimitsScreen())),
                      ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'Appearance', 'Внешний вид'),
                    children: [
                      SettingsRow(
                        icon: Icons.brightness_6_outlined,
                        title: tr(context, 'Theme', 'Тема'),
                        value: switch (app.themeMode) {
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                          ThemeMode.system => 'System',
                        },
                        onTap: () => _theme(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.palette_outlined,
                        title: tr(context, 'Accent', 'Акцент'),
                        value: app.accent,
                        onTap: () => _accent(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.language_rounded,
                        title: tr(context, 'Language', 'Язык'),
                        value: switch (app.language) {
                          'ru' => 'Русский',
                          'en' => 'English',
                          _ => tr(context, 'System', 'Системный'),
                        },
                        onTap: () => _language(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.format_size_rounded,
                        title: tr(context, 'Chat text size', 'Размер текста в чате'),
                        value: '${(app.chatScale * 100).round()}%',
                        onTap: () => _chatScale(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.keyboard_alt_outlined,
                        title: tr(context, 'Send with hardware Enter', 'Отправлять по Enter на клавиатуре'),
                        subtitle: tr(context, 'Shift+Enter adds a line break', 'Shift+Enter — перенос строки'),
                        trailing: Switch.adaptive(
                          value: app.enterSends,
                          activeColor: p.accent,
                          onChanged: (v) => app.setEnterSends(v),
                        ),
                      ),
                      SettingsRow(
                        icon: Icons.vibration_rounded,
                        title: tr(context, 'Haptics', 'Тактильность'),
                        subtitle: tr(context, 'Vibrate on taps and long presses', 'Вибрация при нажатиях'),
                        trailing: Switch.adaptive(
                          value: app.haptics,
                          activeColor: p.accent,
                          onChanged: (v) => app.setHaptics(v),
                        ),
                      ),
                      SettingsRow(
                        icon: Icons.volume_up_outlined,
                        title: tr(context, 'Sounds', 'Звуки'),
                        subtitle: tr(context, 'A quiet click when a message is sent', 'Тихий щелчок при отправке'),
                        trailing: Switch.adaptive(
                          value: app.sounds,
                          activeColor: p.accent,
                          onChanged: (v) => app.setSounds(v),
                        ),
                      ),
                      SettingsRow(
                        icon: Icons.psychology_outlined,
                        title: tr(context, 'Show reasoning', 'Показывать рассуждения'),
                        subtitle: tr(context, 'Display the model\'s thinking notes', 'Показывать заметки размышлений модели'),
                        trailing: Switch.adaptive(
                          value: app.showThinking,
                          activeColor: p.accent,
                          onChanged: (v) => app.setShowThinking(v),
                        ),
                      ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'Notifications', 'Уведомления'),
                    children: [
                      SettingsRow(
                        icon: Icons.task_alt_rounded,
                        title: tr(context, 'Turn finished', 'Ход завершён'),
                        subtitle: tr(context, 'Notify when a reply finishes in the background', 'Сообщать о готовом ответе в фоне'),
                        trailing: Switch.adaptive(
                          value: app.notifyFinished,
                          activeColor: p.accent,
                          onChanged: (v) => app.setNotifyFinished(v),
                        ),
                      ),
                      SettingsRow(
                        icon: Icons.error_outline_rounded,
                        title: tr(context, 'Errors and stops', 'Ошибки и остановки'),
                        subtitle: tr(context, 'Notify when a turn fails in the background', 'Сообщать об ошибке хода в фоне'),
                        trailing: Switch.adaptive(
                          value: app.notifyFailed,
                          activeColor: p.accent,
                          onChanged: (v) => app.setNotifyFailed(v),
                        ),
                      ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'Engine', 'Движок'),
                    footer: tr(context, 'The Linux runtime lives in this app\'s private storage. Stopping it keeps every conversation and file.', 'Linux-среда хранится в приватной папке приложения. Остановка не удаляет разговоры и файлы.'),
                    children: [
                      SettingsRow(
                        icon: Icons.memory_rounded,
                        title: tr(context, 'Local runtime', 'Локальная среда'),
                        subtitle: 'Ubuntu · Python 3.12 · PRoot',
                        trailing: StatusChip(
                          label: _phase(runtime.phase),
                          color: runtime.running ? p.success : runtime.failed ? p.danger : p.warning,
                          pulse: runtime.busy,
                        ),
                      ),
                      SettingsRow(
                        icon: Icons.restart_alt_rounded,
                        title: tr(context, 'Restart engine', 'Перезапустить движок'),
                        subtitle: tr(context, 'Use after changing settings deep inside Freehand', 'Если менял настройки внутри Freehand'),
                        onTap: runtime.running ? () => app.restartRuntime() : () => app.installAndStart(),
                      ),
                      SettingsRow(
                        icon: Icons.receipt_long_outlined,
                        title: tr(context, 'Engine logs', 'Логи движка'),
                        onTap: () => _logs(context),
                      ),
                      SettingsRow(
                        icon: Icons.sd_card_outlined,
                        title: tr(context, 'Phone files at /sdcard', 'Файлы телефона в /sdcard'),
                        subtitle: tr(context, 'Let the agent see Downloads, photos and projects', 'Разрешить агенту видеть загрузки, фото и проекты'),
                        trailing: Switch.adaptive(
                          value: app.phoneStorage,
                          activeColor: p.accent,
                          onChanged: (value) async {
                            await app.setPhoneStorage(value);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(tr(context, 'Restart the engine to apply this', 'Перезапусти движок, чтобы применить'))),
                              );
                            }
                          },
                        ),
                      ),
                      if (runtime.running)
                        SettingsRow(
                          icon: Icons.stop_circle_outlined,
                          title: tr(context, 'Stop engine', 'Остановить движок'),
                          danger: true,
                          onTap: () => app.stopRuntime(),
                        ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'Data', 'Данные'),
                    children: [
                      SettingsRow(
                        icon: Icons.extension_outlined,
                        title: tr(context, 'Skills', 'Skills'),
                        subtitle: tr(context, 'Reusable task instructions the model can read', 'Многоразовые инструкции для модели'),
                        value: '${settings?.skills.length ?? 0}',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkillsScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.hub_outlined,
                        title: tr(context, 'MCP servers', 'MCP-серверы'),
                        subtitle: tr(context, 'Extra tools over stdio or HTTP', 'Дополнительные инструменты через stdio или HTTP'),
                        value: '${settings?.mcp.length ?? 0}',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const McpScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.archive_outlined,
                        title: tr(context, 'Archived conversations', 'Архив разговоров'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ArchivedScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.delete_outline_rounded,
                        title: tr(context, 'Trash', 'Корзина'),
                        subtitle: tr(context, 'Restore or permanently remove deleted conversations', 'Восстановить или удалить удалённые разговоры'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrashScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.workspaces_outline,
                        title: tr(context, 'Workspaces', 'Workspaces'),
                        subtitle: tr(context, 'Temporary worktrees and disk space', 'Временные worktree и место на диске'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorkspacesScreen())),
                      ),
                      SettingsRow(
                        icon: Icons.folder_outlined,
                        title: tr(context, 'Data folder', 'Папка данных'),
                        value: settings?.home ?? '',
                        subtitle: tr(context, 'Conversations, keys and projects live here', 'Здесь лежат разговоры, ключи и проекты'),
                      ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'Connection', 'Подключение'),
                    footer: app.manual
                        ? 'This app talks to a Freehand server instead of the on-device engine.'
                        : 'The app is using its own on-device engine.',
                    children: [
                      SettingsRow(
                        icon: Icons.dns_outlined,
                        title: app.manual ? 'Server connection' : 'Connect to a server',
                        subtitle: app.manual ? (runtime.url ?? '') : 'Drive Freehand on a computer or VPS',
                        onTap: () => showConnectServerSheet(context),
                      ),
                      if (app.manual)
                        SettingsRow(
                          icon: Icons.link_off_rounded,
                          title: tr(context, 'Forget this server', 'Забыть этот сервер'),
                          danger: true,
                          onTap: () => app.logoutManual(),
                        ),
                    ],
                  ),
                  SettingsSection(
                    title: tr(context, 'About', 'О приложении'),
                    children: [
                      SettingsRow(
                        icon: Icons.info_outline_rounded,
                        title: tr(context, 'Freehand for Android', 'Freehand для Android'),
                        subtitle: 'Python agent ${settings?.version ?? runtime.version ?? ''}',
                        value: app.appVersion.isNotEmpty ? app.appVersion : (settings?.version ?? ''),
                        onTap: () => _about(context),
                      ),
                      SettingsRow(
                        icon: Icons.code_rounded,
                        title: tr(context, 'Freehand source', 'Исходники Freehand'),
                        onTap: () => launchUrl(Uri.parse('https://github.com/microsoft/FreeHand')),
                      ),
                      SettingsRow(
                        icon: Icons.favorite_outline_rounded,
                        title: tr(context, 'This project', 'Этот проект'),
                        onTap: () => launchUrl(Uri.parse('https://github.com/cfyz1297/freehand-android')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Freehand is MIT-licensed by Microsoft.\nThis app is AGPL-3.0. PRoot is GPL-2.0.',
                      textAlign: TextAlign.center,
                      style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.6, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _phase(String phase) => switch (phase) {
        'running' => 'Running',
        'starting' => 'Starting',
        'installing' => 'Installing',
        'installed' => 'Stopped',
        'stopping' => 'Stopping',
        'error' => 'Error',
        _ => 'Not installed',
      };

  Future<void> _theme(BuildContext context, AppState app) async {
    final p = context.colors;
    final value = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 18),
              Text(tr(context, 'Theme', 'Тема'), style: context.text.headlineMedium),
              const SizedBox(height: 10),
              for (final entry in [(ThemeMode.system, 'System', Icons.brightness_auto_rounded), (ThemeMode.light, 'Light', Icons.light_mode_outlined), (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined)])
                ListTile(
                  leading: Icon(entry.$3, size: 19),
                  title: Text(entry.$2),
                  trailing: app.themeMode == entry.$1 ? Icon(Icons.check_rounded, size: 18, color: p.accent) : null,
                  onTap: () => Navigator.pop(context, entry.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (value != null) await app.setTheme(value);
  }

  Future<void> _language(BuildContext context, AppState app) async {
    final p = context.colors;
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in const [('system', 'System', 'Системный'), ('ru', 'Русский', 'Русский'), ('en', 'English', 'English')])
              ListTile(
                title: Text(tr(context, entry.$2, entry.$3), style: context.text.bodyMedium),
                trailing: app.language == entry.$1 ? Icon(Icons.check_rounded, color: p.accent) : null,
                onTap: () => Navigator.pop(context, entry.$1),
              ),
          ],
        ),
      ),
    );
    if (value != null) await app.setLanguage(value);
  }

  Future<void> _chatScale(BuildContext context, AppState app) async {
    final p = context.colors;
    final value = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final scale in const [0.9, 1.0, 1.15, 1.3])
              ListTile(
                title: Text('${(scale * 100).round()}%', style: context.text.bodyMedium),
                trailing: (app.chatScale - scale).abs() < 0.01 ? Icon(Icons.check_rounded, color: p.accent) : null,
                onTap: () => Navigator.pop(context, scale),
              ),
          ],
        ),
      ),
    );
    if (value != null) await app.setChatScale(value);
  }

  Future<void> _accent(BuildContext context, AppState app) async {
    final p = context.colors;
    final value = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 18),
              Text(tr(context, 'Accent', 'Акцент'), style: context.text.headlineMedium),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: AppState.accents.entries.map((entry) {
                  final active = entry.key == app.accent;
                  return GestureDetector(
                    onTap: () => Navigator.pop(context, entry.key),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: entry.value,
                        shape: BoxShape.circle,
                        border: Border.all(color: active ? p.ink : Colors.transparent, width: 2),
                      ),
                      child: active ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
    if (value != null) await app.setAccent(value);
  }

  Future<void> _logs(BuildContext context) async {
    final logs = await RuntimeBridge().logs();
    if (!context.mounted) return;
    final p = context.colors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
              child: Row(
                children: [
                  Text(tr(context, 'Engine logs', 'Логи движка'), style: context.text.headlineSmall),
                  const Spacer(),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(14)),
                child: SingleChildScrollView(
                  child: SelectableText(
                    logs.isEmpty ? 'No logs yet.' : logs,
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.5, color: p.muted),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _about(BuildContext context) async {
    final p = context.colors;
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrushMark(size: 54),
              const SizedBox(height: 14),
              Text('Freehand', style: context.text.displaySmall),
              const SizedBox(height: 4),
              Text('Give the model a freehand.', style: context.text.bodySmall?.copyWith(color: p.muted, fontStyle: FontStyle.italic)),
              const SizedBox(height: 16),
              Text(
                'The original Freehand harness by Microsoft, running as Python inside a private Ubuntu environment on this phone. '
                'The interface is built with Flutter and talks to Freehand\'s own local API.',
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.55),
              ),
              const SizedBox(height: 18),
              Text('AGPL-3.0-or-later · Freehand MIT · PRoot GPL-2.0',
                  style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.running, required this.phase, required this.version, required this.account, required this.onTap});
  final bool running;
  final String phase;
  final String version;
  final String account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [p.surface, p.surfaceAlt.withOpacity(0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.hairline, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(13)),
                  child: const Center(child: BrushMark(size: 26, muted: false)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(account, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text('Freehand $version', style: context.text.labelSmall?.copyWith(color: p.faint)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: p.faint),
              ],
            ),
            const SizedBox(height: 14),
            Divider(color: p.hairline, height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                StatusDot(color: running ? p.success : p.warning, size: 6, pulse: running),
                const SizedBox(width: 7),
                Text(
                  running ? 'On-device engine · running' : 'On-device engine · $phase',
                  style: context.text.labelSmall?.copyWith(color: p.muted),
                ),
                const Spacer(),
                Icon(Icons.memory_rounded, size: 14, color: p.faint),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
