import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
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
    final running = app.overview?.allSessions.where((s) => s.busy).toList() ?? const <SessionRow>[];
    final recent = app.overview?.allSessions.take(12).toList() ?? const <SessionRow>[];
    final p = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [
          IconButton(onPressed: () => app.refresh(), icon: const Icon(Icons.refresh_rounded, size: 20)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          if (running.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: EmptyView(
                icon: Icons.monitor_heart_outlined,
                title: 'Nothing is running',
                message: 'Conversations that are working show up here.',
              ),
            )
          else ...[
            Text('RUNNING', style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
            const SizedBox(height: 8),
            ...running.map((s) => _ActivityTile(session: s, running: true)),
          ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('RECENT', style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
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
    return Pressable(
      onTap: () => Navigator.pop(context, session),
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: running ? p.accent.withOpacity(0.25) : p.hairline, width: 0.7),
        ),
        child: Row(
          children: [
            StatusDot(color: running ? p.accent : p.faint, size: 6, pulse: running),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(session.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text('${session.project} · ${running ? 'working now' : '${relativeTime(session.asked ?? session.updated)} ago'}',
                      style: context.text.labelSmall?.copyWith(color: p.faint)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 17, color: p.faint),
          ],
        ),
      ),
    );
  }
}
