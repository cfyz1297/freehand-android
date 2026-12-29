import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/diagnostics.dart';
import 'all_features_screen.dart';
import 'settings_search.dart';
import 'limits_screen.dart';
import 'archived_screen.dart';
import 'trash_screen.dart';
import 'workspaces_screen.dart';
import 'mcp_screen.dart';
import 'skills_screen.dart';

import '../../core/i18n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/update_checker.dart';
import '../../core/url_utils.dart';
import '../../core/voice.dart';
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
                    onPressed: () async {
                      final target = await Navigator.of(context).push<String>(
                        MaterialPageRoute(builder: (_) => const SettingsSearchScreen()),
                      );
                      if (target == null || !context.mounted) return;
                      final anchor = settingsAnchorKey(target).currentContext;
                      if (anchor != null) {
                        await Scrollable.ensureVisible(
                          anchor,
                          duration: AppMotion.of(context, AppMotion.base),
                          curve: AppMotion.enter,
                          alignment: 0.15,
                        );
                      }
                    },
                    icon: const Icon(Icons.search_rounded, size: 20),
                  ),
                  const BrushMark(size: 19),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                child: Column(children: [
                  _OverviewCard(
                    running: runtime.running,
                    phase: runtime.phase,
                    version: app.appVersion.isNotEmpty ? app.appVersion : (runtime.version ?? ''),
                    account: account.isEmpty ? tr(context, 'No model connected', 'Модель не подключена') : account.map((c) => c.label).join(', '),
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
                        id: 'models',
                        icon: Icons.key_rounded,
                        title: tr(context, 'Models & keys', 'Модели и ключи'),
                        subtitle: account.isEmpty
                            ? tr(context, 'Connect OpenAI, Anthropic, OpenRouter…', 'Подключи OpenAI, Anthropic, OpenRouter…')
                            : tr(context, '${account.length} connected', 'Подключено: ${account.length}'),
                        onTap: () => showProviderSheet(context, app),
                      ),
                      SettingsRow(
                        id: 'limits',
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
                        id: 'theme',
                        icon: Icons.brightness_6_outlined,
                        title: tr(context, 'Theme', 'Тема'),
                        value: switch (app.themeMode) {
                          ThemeMode.light => tr(context, 'Light', 'Светлая'),
                          ThemeMode.dark => tr(context, 'Dark', 'Тёмная'),
                          ThemeMode.system => tr(context, 'System', 'Системная'),
                        },
                        onTap: () => _theme(context, app),
                      ),
                      SettingsRow(
                        id: 'accent',
                        icon: Icons.palette_outlined,
                        title: tr(context, 'Accent', 'Акцент'),
                        value: app.accent,
                        onTap: () => _accent(context, app),
                      ),
                      SettingsRow(
                        id: 'language',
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
                        id: 'text_size',
                        icon: Icons.format_size_rounded,
                        title: tr(context, 'Chat text size', 'Размер текста в чате'),
                        value: '${(app.chatScale * 100).round()}%',
                        onTap: () => _chatScale(context, app),
                      ),
                      SettingsRow(
                        id: 'enter_sends',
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
                        id: 'thinking',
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
                        id: 'notify_finished',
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
                        id: 'notify_failed',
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
                    title: tr(context, 'Voice', 'Голос'),
                    children: [
                      SettingsRow(
                        id: 'voice_locale',
                        icon: Icons.record_voice_over_outlined,
                        title: tr(context, 'Read aloud language', 'Язык озвучивания'),
                        subtitle: tr(context, 'System default, English or Russian', 'Системный, English или Русский'),
                        value: switch (app.voiceLocale) {
                          'en' => 'English',
                          'ru' => 'Русский',
                          _ => tr(context, 'System', 'Системный'),
                        },
                        onTap: () => _voiceLocale(context, app),
                      ),
                      SettingsRow(
                        id: 'voice',
                        icon: Icons.speaker_outlined,
                        title: tr(context, 'Reading voice', 'Голос озвучивания'),
                        subtitle: tr(context, 'Choose an installed system voice', 'Выбери установленный системный голос'),
                        value: app.voiceName.isEmpty ? tr(context, 'System default', 'Системный') : app.voiceName,
                        onTap: () => _readingVoice(context, app),
                      ),
                      SettingsRow(
                        id: 'voice_offline',
                        icon: Icons.offline_pin_outlined,
                        title: tr(context, 'Prefer on-device recognition', 'Предпочитать распознавание на устройстве'),
                        subtitle: tr(context, 'Ask Android to use offline speech recognition when available', 'Просить Android об офлайн-распознавании, если оно доступно'),
                        trailing: Switch.adaptive(
                          value: app.voiceOffline,
                          activeColor: p.accent,
                          onChanged: (value) => app.setVoiceOffline(value),
                        ),
                      ),
                      SettingsRow(
                        id: 'voice_service',
                        icon: Icons.hearing_outlined,
                        title: tr(context, 'Recognition service', 'Сервис распознавания'),
                        subtitle: tr(context, 'Choose an installed Android speech service', 'Выбери установленный сервис распознавания Android'),
                        value: app.speechService.isEmpty
                            ? tr(context, 'System default', 'Системный')
                            : app.speechService.split('/').first,
                        onTap: () => _speechService(context, app),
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
                          label: _phase(context, runtime.phase),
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
                        id: 'reset_runtime',
                        icon: Icons.restart_alt_rounded,
                        title: tr(context, 'Reset Linux runtime', 'Сбросить Linux-среду'),
                        subtitle: tr(context, 'Reinstall Ubuntu, Python and PRoot; keep conversations and keys',
                            'Переустановить Ubuntu, Python и PRoot; разговоры и ключи сохранятся'),
                        onTap: runtime.busy ? null : () => _resetRuntime(context, app, deleteData: false),
                      ),
                      SettingsRow(
                        id: 'delete_data',
                        icon: Icons.delete_forever_outlined,
                        title: tr(context, 'Delete local data', 'Удалить локальные данные'),
                        subtitle: tr(context, 'Remove the runtime, conversations, keys and projects', 'Удалить среду, разговоры, ключи и проекты'),
                        danger: true,
                        onTap: runtime.busy ? null : () => _resetRuntime(context, app, deleteData: true),
                      ),
                      SettingsRow(
                        id: 'logs',
                        icon: Icons.receipt_long_outlined,
                        title: tr(context, 'Engine logs', 'Логи движка'),
                        onTap: () => _logs(context),
                      ),
                      SettingsRow(
                        id: 'diagnostics',
                        icon: Icons.bug_report_outlined,
                        title: tr(context, 'Diagnostics', 'Диагностика'),
                        subtitle: tr(context, 'Versions and redacted logs as a ZIP to share', 'Версии и очищенные логи одним ZIP-файлом'),
                        onTap: () => _diagnostics(context, app),
                      ),
                      SettingsRow(
                        id: 'phone_storage',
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
                        ? tr(context, 'This app talks to a Freehand server instead of the on-device engine.',
                            'Приложение общается с сервером Freehand вместо локального движка.')
                        : tr(context, 'The app is using its own on-device engine.', 'Приложение использует собственный локальный движок.'),
                      children: [
                        SettingsRow(
                          icon: Icons.dns_outlined,
                          title: app.manual
                              ? tr(context, 'Server connection', 'Подключение к серверу')
                              : tr(context, 'Connect to a server', 'Подключиться к серверу'),
                          subtitle: app.manual
                              ? (runtime.url ?? '')
                              : tr(context, 'Drive Freehand on a computer or VPS', 'Запусти Freehand на компьютере или VPS'),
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
                        subtitle: tr(context, 'Python agent ${settings?.version ?? runtime.version ?? ''}',
                            'Python-агент ${settings?.version ?? runtime.version ?? ''}'),
                        value: app.appVersion.isNotEmpty ? app.appVersion : (settings?.version ?? ''),
                        onTap: () => _about(context),
                      ),
                      SettingsRow(
                        icon: Icons.code_rounded,
                        title: tr(context, 'Freehand source', 'Исходники Freehand'),
                        onTap: () => openExternalUrl('https://github.com/microsoft/FreeHand'),
                      ),
                      SettingsRow(
                        id: 'updates',
                        icon: Icons.system_update_alt_rounded,
                        title: tr(context, 'Check for updates', 'Проверить обновления'),
                        subtitle: tr(context, 'Latest GitHub release of this app', 'Последний релиз приложения на GitHub'),
                        onTap: () => _checkUpdates(context, app),
                      ),
                      SettingsRow(
                        icon: Icons.favorite_outline_rounded,
                        title: tr(context, 'This project', 'Этот проект'),
                        onTap: () => openExternalUrl('https://github.com/cfyz1297/freehand-android'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      tr(context, 'Freehand is MIT-licensed by Microsoft.\nThis app is AGPL-3.0. PRoot is GPL-2.0.',
                          'Freehand распространяется по лицензии MIT от Microsoft.\nЭто приложение под AGPL-3.0. PRoot под GPL-2.0.'),
                      textAlign: TextAlign.center,
                      style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.6, fontSize: 9.5),
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _resetRuntime(BuildContext context, AppState app, {required bool deleteData}) async {
    final p = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          deleteData
              ? tr(context, 'Delete all local data?', 'Удалить все локальные данные?')
              : tr(context, 'Reset the Linux runtime?', 'Сбросить Linux-среду?'),
          style: context.text.headlineSmall,
        ),
        content: Text(
          deleteData
              ? tr(context,
                  'The runtime, every conversation, saved model keys, skills and project files in the app\'s private folder will be deleted. This cannot be undone.',
                  'Среда, все разговоры, сохранённые ключи моделей, skills и файлы проектов в приватной папке приложения будут удалены. Отменить это нельзя.')
              : tr(context,
                  'The engine stops and Ubuntu, Python and PRoot are unpacked again. Conversations, keys and project files are kept.',
                  'Движок остановится, Ubuntu, Python и PRoot будут распакованы заново. Разговоры, ключи и файлы проектов сохранятся.'),
          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: deleteData ? p.danger : p.ink,
              foregroundColor: deleteData ? Colors.white : p.bg,
            ),
            child: Text(deleteData ? tr(context, 'Delete everything', 'Удалить всё') : tr(context, 'Reset runtime', 'Сбросить среду')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await app.resetRuntime(deleteData: deleteData);
    if (!context.mounted) return;
    final error = app.runtime.error;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (!app.manual) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Local runtime was reset', 'Локальная среда сброшена'))),
      );
    }
  }

  Future<void> _diagnostics(BuildContext context, AppState app) async {
    final p = context.colors;
    final log = await app.engineLogs();
    if (!context.mounted) return;
    final findings = analyzeDiagnostics(runtime: app.runtime, engineLog: log);
    final zip = buildDiagnosticsZip(
      appVersion: app.appVersion,
      engineVersion: app.settings?.version ?? app.runtime.version ?? '',
      runtime: app.runtime,
      engineLog: log,
      platform: 'Android',
      findings: findings,
    );
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Share diagnostics?', 'Поделиться диагностикой?'), style: context.text.headlineSmall),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context,
                    'The ZIP contains app and engine versions, runtime status and engine logs with tokens removed. Ask AI sends the same redacted snapshot to a new chat with the active model. Logs can still contain conversation text and file paths; review before sending.',
                    'ZIP содержит версии приложения и движка, состояние среды и логи движка без токенов. Ask AI отправляет тот же очищенный снимок в новый чат активной модели. В логах всё ещё могут быть текст разговоров и пути к файлам — проверь перед отправкой.'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
              ),
              const SizedBox(height: 10),
              for (final finding in findings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        switch (finding.severity) {
                          DiagnosticSeverity.error => Icons.error_outline_rounded,
                          DiagnosticSeverity.warning => Icons.warning_amber_rounded,
                          DiagnosticSeverity.info => Icons.info_outline_rounded,
                        },
                        size: 15,
                        color: switch (finding.severity) {
                          DiagnosticSeverity.error => p.danger,
                          DiagnosticSeverity.warning => p.warning,
                          DiagnosticSeverity.info => p.muted,
                        },
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          finding.title,
                          style: context.text.labelSmall?.copyWith(color: p.ink, fontSize: 11.5, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
          TextButton(
            onPressed: () => Navigator.pop(context, 'ai'),
            child: Text(tr(context, 'Ask AI', 'Спросить ИИ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'zip'),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Prepare ZIP', 'Собрать ZIP')),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'ai') {
      try {
        final prompt = diagnosticsPrompt(
          appVersion: app.appVersion,
          engineVersion: app.settings?.version ?? app.runtime.version ?? '',
          runtime: app.runtime,
          engineLog: log,
          findings: findings,
        );
        final chat = await app.startDiagnosticsChat(prompt);
        app.setActiveChat(chat);
        if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
      return;
    }
    try {
      await Share.shareXFiles([
        XFile.fromData(zip, name: 'freehand-diagnostics.zip', mimeType: 'application/zip'),
      ], subject: tr(context, 'Freehand diagnostics', 'Диагностика Freehand'));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _voiceLocale(BuildContext context, AppState app) async {
    final p = context.colors;
    final value = await showModalBottomSheet<String>(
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
                  Expanded(child: Text(tr(context, 'Read aloud language', 'Язык озвучивания'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            for (final entry in const [
              ('system', 'System default', 'Системный'),
              ('en', 'English', 'English'),
              ('ru', 'Русский', 'Русский'),
            ])
              ListTile(
                leading: Icon(
                  app.voiceLocale == entry.$1 ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 19,
                  color: app.voiceLocale == entry.$1 ? p.accent : p.muted,
                ),
                title: Text(tr(context, entry.$2, entry.$3), style: context.text.bodyMedium),
                onTap: () => Navigator.pop(context, entry.$1),
              ),
          ],
        ),
      ),
    );
    if (value != null) await app.setVoiceLocale(value);
  }

  Future<void> _readingVoice(BuildContext context, AppState app) async {
    final p = context.colors;
    final voices = await Voice.voices();
    if (!context.mounted) return;
    if (voices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'No system voices are available', 'Системные голоса недоступны'))),
      );
      return;
    }
    final value = await showModalBottomSheet<String>(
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
                  Expanded(child: Text(tr(context, 'Reading voice', 'Голос озвучивания'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: Icon(
                      app.voiceName.isEmpty ? Icons.check_circle_rounded : Icons.circle_outlined,
                      size: 19,
                      color: app.voiceName.isEmpty ? p.accent : p.muted,
                    ),
                    title: Text(tr(context, 'System default', 'Системный'), style: context.text.bodyMedium),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                  for (final voice in voices)
                    ListTile(
                      leading: Icon(
                        app.voiceName == voice.name ? Icons.check_circle_rounded : Icons.circle_outlined,
                        size: 19,
                        color: app.voiceName == voice.name ? p.accent : p.muted,
                      ),
                      title: Text('${voice.locale} · ${voice.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
                      subtitle: Text(
                        voice.local ? tr(context, 'On device', 'На устройстве') : tr(context, 'Network voice', 'Сетевой голос'),
                        style: context.text.labelSmall?.copyWith(color: p.faint),
                      ),
                      onTap: () => Navigator.pop(context, voice.name),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (value != null) await app.setVoiceName(value);
  }

  Future<void> _speechService(BuildContext context, AppState app) async {
    final p = context.colors;
    final services = await Voice.speechServices();
    if (!context.mounted) return;
    if (services.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'No speech services are available', 'Сервисы распознавания недоступны'))),
      );
      return;
    }
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
                child: Row(
                  children: [
                    Expanded(child: Text(tr(context, 'Recognition service', 'Сервис распознавания'), style: context.text.headlineSmall)),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                  ],
                ),
              ),
              ListTile(
                leading: Icon(
                  app.speechService.isEmpty ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 19,
                  color: app.speechService.isEmpty ? p.accent : p.muted,
                ),
                title: Text(tr(context, 'System default', 'Системный'), style: context.text.bodyMedium),
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final service in services)
                ListTile(
                  leading: Icon(
                    app.speechService == service.id ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: 19,
                    color: app.speechService == service.id ? p.accent : p.muted,
                  ),
                  title: Text(service.label.isEmpty ? service.id : service.label, style: context.text.bodyMedium),
                  subtitle: Text(service.packageName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint)),
                  onTap: () => Navigator.pop(context, service.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (value != null) await app.setSpeechService(value);
  }

  Future<void> _checkUpdates(BuildContext context, AppState app) async {
    final checker = UpdateChecker();
    ReleaseInfo? release;
    String? error;
    try {
      release = await checker.latest();
    } catch (e) {
      error = '$e';
    } finally {
      checker.close();
    }
    if (!context.mounted) return;
    final current = app.appVersion.isEmpty ? '0.0.0' : app.appVersion;
    final p = context.colors;
    if (error != null || release == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Update check failed: $error', 'Не удалось проверить обновления: $error'))),
      );
      return;
    }
    final info = release;
    final newer = isNewerVersion(current, info.version);
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          newer ? tr(context, 'Update available', 'Доступно обновление') : tr(context, 'You are up to date', 'Обновлений нет'),
          style: context.text.headlineSmall,
        ),
        content: Text(
          tr(context,
              'Installed: $current\nLatest release: ${info.version}\n\nThe APK is installed from the GitHub release page.',
              'Установлено: $current\nПоследний релиз: ${info.version}\n\nAPK устанавливается со страницы релиза на GitHub.'),
          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Close', 'Закрыть'))),
          if (newer)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
              child: Text(tr(context, 'Open release', 'Открыть релиз')),
            ),
        ],
      ),
    );
    if (open == true && context.mounted) {
      await openExternalUrl(info.url);
    }
  }

  String _phase(BuildContext context, String phase) => switch (phase) {
        'running' => tr(context, 'Running', 'Работает'),
        'starting' => tr(context, 'Starting', 'Запускается'),
        'installing' => tr(context, 'Installing', 'Устанавливается'),
        'installed' => tr(context, 'Stopped', 'Остановлен'),
        'stopping' => tr(context, 'Stopping', 'Останавливается'),
        'error' => tr(context, 'Error', 'Ошибка'),
        _ => tr(context, 'Not installed', 'Не установлен'),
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
              for (final entry in [
                (ThemeMode.system, 'System', Icons.brightness_auto_rounded, 'Системная'),
                (ThemeMode.light, 'Light', Icons.light_mode_outlined, 'Светлая'),
                (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined, 'Тёмная'),
              ])
                ListTile(
                  leading: Icon(entry.$3, size: 19),
                  title: Text(tr(context, entry.$2, entry.$4)),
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
                    logs.isEmpty ? tr(context, 'No logs yet.', 'Логов пока нет.') : logs,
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
              Text(tr(context, 'Give the model a freehand.', 'Дай модели свободу действий.'),
                  style: context.text.bodySmall?.copyWith(color: p.muted, fontStyle: FontStyle.italic)),
              const SizedBox(height: 16),
              Text(
                tr(context,
                    'The original Freehand harness by Microsoft, running as Python inside a private Ubuntu environment on this phone. '
                        'The interface is built with Flutter and talks to Freehand\'s own local API.',
                    'Оригинальный harness Freehand от Microsoft работает на Python в приватной среде Ubuntu на этом телефоне. '
                        'Интерфейс написан на Flutter и общается с локальным API Freehand.'),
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

String _phaseRu(String phase) => switch (phase) {
      'running' => 'Работает',
      'starting' => 'Запускается',
      'installing' => 'Устанавливается',
      'installed' => 'Остановлен',
      'stopping' => 'Останавливается',
      'error' => 'Ошибка',
      _ => 'Не установлен',
    };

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
                  running
                      ? tr(context, 'On-device engine · running', 'Локальный движок · работает')
                      : tr(context, 'On-device engine · $phase', 'Локальный движок · ${_phaseRu(phase)}'),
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
