import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';
import '../common/status_dot.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final waiting = app.overview?.allSessions.where((s) => s.questionCount > 0).toList() ?? const <SessionRow>[];
    final running = app.overview?.allSessions.where((s) => s.busy && s.questionCount == 0).toList() ?? const <SessionRow>[];
    final recent = app.overview?.allSessions.where((s) => !s.busy && s.questionCount == 0).take(12).toList() ?? const <SessionRow>[];
    final p = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Activity', 'Активность')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [
          IconButton(
            onPressed: () => app.refresh(),
            tooltip: tr(context, 'Refresh', 'Обновить'),
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          if (waiting.isEmpty && running.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: EmptyView(
                icon: Icons.monitor_heart_outlined,
                title: tr(context, 'Nothing is running', 'Ничего не выполняется'),
                message: tr(context,
                    'Conversations that are working or waiting for an answer show up here.',
                    'Здесь появятся разговоры, которые работают или ждут ответа.'),
              ),
            ),
          if (waiting.isNotEmpty) ...[
            Text(tr(context, 'WAITING FOR ANSWER', 'ЖДУТ ОТВЕТА'),
                style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            ...waiting.map((s) => _ActivityTile(session: s, running: false)),
          ],
          if (running.isNotEmpty) ...[
            if (waiting.isNotEmpty) const SizedBox(height: 22),
            Text(tr(context, 'RUNNING', 'В РАБОТЕ'),
                style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            ...running.map((s) => _ActivityTile(session: s, running: true)),
          ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(tr(context, 'RECENT', 'НЕДАВНИЕ'),
                style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            ...recent.map((s) => _ActivityTile(session: s, running: s.busy)),
          ],
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.session, required this.running});
  final SessionRow session;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final waiting = session.questionCount > 0;
    final active = waiting || running;
    final detail = waiting
        ? tr(context, 'waiting for your answer', 'ждёт твоего ответа')
        : running
            ? tr(context, 'working now', 'работает сейчас')
            : tr(context, '${relativeTime(session.asked ?? session.updated)} ago',
                '${relativeTime(session.asked ?? session.updated)} назад');
    return Pressable(
      onTap: () => Navigator.pop(context, session),
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? p.accent.withOpacity(0.25) : p.hairline, width: 0.7),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Center(
                child: waiting
                    ? Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
                        child: Icon(Icons.help_outline_rounded, size: 14, color: p.accent),
                      )
                    : StatusDot(color: running ? p.accent : p.faint, size: 6, pulse: running),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(session.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text('${session.project} · $detail',
                      style: context.text.labelSmall?.copyWith(color: p.faint)),
                ],
              ),
            ),
            if (waiting)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  '${session.questionCount}',
                  style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w800),
                ),
              ),
            Icon(Icons.chevron_right_rounded, size: 17, color: p.faint),
          ],
        ),
      ),
    );
  }
}
