import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';

class LimitsScreen extends StatefulWidget {
  const LimitsScreen({super.key});

  @override
  State<LimitsScreen> createState() => _LimitsScreenState();
}

class _LimitsScreenState extends State<LimitsScreen> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AppState>().api;
      if (api == null) throw StateError('Not connected');
      final data = await api.workbenchGet('limits', query: {'fresh': '1'});
      if (mounted) setState(() => _rows = asList(data['items']).map(asMap).toList());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Plan limits', 'Лимиты тарифа')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 20))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
              ? EmptyView(icon: Icons.speed_outlined, title: tr(context, 'Could not check limits', 'Не удалось проверить лимиты'), message: _error)
              : _rows.isEmpty
                  ? EmptyView(
                      icon: Icons.speed_outlined,
                      title: tr(context, 'No plan limits here', 'Лимиты недоступны'),
                      message: tr(context,
                          'Freehand can read plan limits through the Codex CLI for a ChatGPT plan. No provider on this phone reports them.',
                          'Freehand умеет читать лимиты ChatGPT-тарифа через Codex CLI. Сейчас ни один провайдер их не отдаёт.'),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      children: [
                        for (final row in _rows) _LimitCard(row: row),
                        const SizedBox(height: 8),
                        Text(
                          tr(context, 'Limits are reported by the provider, not estimated by Freehand.',
                              'Лимиты сообщает провайдер, Freehand их не оценивает.'),
                          style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.5),
                        ),
                      ],
                    ),
    );
  }
}

class _LimitCard extends StatelessWidget {
  const _LimitCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final state = strOf(row['state'], 'ok');
    final windows = asList(row['windows']).map(asMap).toList();
    final ok = state == 'ok';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.hairline, width: 0.7)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(strOf(row['name'], strOf(row['id'])), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              if (strOf(row['plan']).isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                  child: Text(strOf(row['plan']), style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          if (strOf(row['source']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(strOf(row['source']), style: context.text.labelSmall?.copyWith(color: p.faint)),
            ),
          if (!ok) ...[
            const SizedBox(height: 10),
            Text(
              switch (state) {
                'missing' => tr(context, 'The Codex CLI that reports this plan is not installed on this phone.', 'Codex CLI, который отдаёт эти лимиты, не установлен на телефоне.'),
                'signed_out' => tr(context, 'Sign in to Codex to read this plan.', 'Войди в Codex, чтобы увидеть лимиты.'),
                _ => strOf(row['detail'], tr(context, 'The provider did not return limits.', 'Провайдер не вернул лимиты.')),
              },
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4),
            ),
            if (strOf(row['install']).isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(strOf(row['install']), style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.faint)),
            ],
          ] else ...[
            const SizedBox(height: 10),
            for (final window in windows) ...[
              _WindowBar(window: window),
              const SizedBox(height: 10),
            ],
          ],
          if (strOf(row['manage']).isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => launchUrl(Uri.parse(strOf(row['manage'])), mode: LaunchMode.externalApplication),
                child: Text(tr(context, 'Manage plan', 'Управлять тарифом')),
              ),
            ),
        ],
      ),
    );
  }
}

String _resetText(double epochSeconds) {
  final at = DateTime.fromMillisecondsSinceEpoch((epochSeconds * 1000).toInt());
  final diff = at.difference(DateTime.now());
  if (diff.isNegative || diff.inMinutes < 1) return 'soon';
  if (diff.inMinutes < 60) return 'in ${diff.inMinutes}m';
  if (diff.inHours < 24) return 'in ${diff.inHours}h';
  return 'in ${diff.inDays}d';
}

class _WindowBar extends StatelessWidget {
  const _WindowBar({required this.window});
  final Map<String, dynamic> window;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final used = (double.tryParse('${window['used_percent'] ?? 0}') ?? 0).clamp(0.0, 100.0);
    final minutes = intOf(window['minutes']);
    final resets = double.tryParse('${window['resets_at'] ?? 0}') ?? 0;
    final label = strOf(window['id']) == 'primary' ? tr(context, 'Primary window', 'Основное окно') : tr(context, 'Secondary window', 'Дополнительное окно');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('$label${minutes > 0 ? ' · ${durationShort(Duration(minutes: minutes))}' : ''}', style: context.text.labelSmall?.copyWith(color: p.muted))),
            Text('${used.round()}%', style: context.text.labelSmall?.copyWith(color: used > 90 ? p.danger : p.ink, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: used / 100,
            minHeight: 6,
            backgroundColor: p.surfaceAlt,
            valueColor: AlwaysStoppedAnimation(used > 90 ? p.danger : p.accent),
          ),
        ),
        if (resets > 0)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              tr(context, 'Resets ${_resetText(resets)}', 'Сброс ${_resetText(resets)}'),
              style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5),
            ),
          ),
      ],
    );
  }
}
