import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/url_utils.dart';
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
  final _goKey = TextEditingController();
  Map<String, dynamic>? _goUsage;
  bool _goLoading = false;
  String? _goError;

  @override
  void dispose() {
    _goKey.dispose();
    super.dispose();
  }

  Future<void> _checkGo() async {
    final key = _goKey.text.trim();
    if (key.isEmpty) return;
    setState(() {
      _goLoading = true;
      _goError = null;
    });
    try {
      final response = await http.get(
        Uri.parse('https://opencode.ai/inference/go/v1/usage'),
        headers: {'Authorization': 'Bearer $key', 'Accept': 'application/json'},
      );
      if (response.statusCode != 200) {
        throw StateError('HTTP ${response.statusCode}: ${response.body.substring(0, response.body.length.clamp(0, 200).toInt())}');
      }
      final data = asMap(jsonDecode(response.body));
      if (mounted) setState(() => _goUsage = asMap(data['usage']));
    } catch (e) {
      if (mounted) setState(() => _goError = '$e');
    } finally {
      if (mounted) setState(() => _goLoading = false);
    }
  }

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
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  children: [
                    _GoLimits(
                      keyController: _goKey,
                      usage: _goUsage,
                      loading: _goLoading,
                      error: _goError,
                      onCheck: _checkGo,
                    ),
                    const SizedBox(height: 14),
                    if (_rows.isEmpty)
                      Text(
                        tr(context,
                            'Freehand can also read ChatGPT plan limits through the Codex CLI. No provider on this phone reports them.',
                            'Ещё Freehand умеет читать лимиты ChatGPT-тарифа через Codex CLI. Сейчас таких провайдеров нет.'),
                        style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
                      )
                    else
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

class _GoLimits extends StatelessWidget {
  const _GoLimits({required this.keyController, required this.usage, required this.loading, required this.error, required this.onCheck});
  final TextEditingController keyController;
  final Map<String, dynamic>? usage;
  final bool loading;
  final String? error;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.hairline, width: 0.7)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('OpenCode Go', style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              if (usage != null) Icon(Icons.check_circle_rounded, size: 18, color: p.success),
            ],
          ),
          Text(tr(context, 'Read the subscription usage directly from OpenCode. The key is not saved.',
              'Показывает расход подписки напрямую из OpenCode. Ключ не сохраняется.'),
              style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: keyController,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: tr(context, 'OpenCode Go API key', 'API-ключ OpenCode Go'),
                    isDense: true,
                    filled: true,
                    fillColor: p.surfaceAlt,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: loading ? null : onCheck,
                style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
                child: loading
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.bg))
                    : Text(tr(context, 'Check', 'Проверить')),
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error!, style: context.text.labelSmall?.copyWith(color: p.danger)),
            ),
          if (usage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  for (final entry in usage!.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Meter(name: entry.key, data: asMap(entry.value), color: p.accent, danger: p.danger),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.name, required this.data, required this.color, required this.danger});
  final String name;
  final Map<String, dynamic> data;
  final Color color;
  final Color danger;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final percent = intOf(data['percent']).clamp(0, 100);
    final resetRaw = strOf(data['resetsAt']);
    final reset = DateTime.tryParse(resetRaw);
    final label = switch (name) {
      'rolling' => tr(context, '5-hour limit', 'Лимит на 5 часов'),
      'weekly' => tr(context, 'Weekly limit', 'Недельный лимит'),
      'monthly' => tr(context, 'Monthly limit', 'Месячный лимит'),
      _ => name,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: context.text.labelSmall?.copyWith(color: p.muted))),
            Text('$percent%', style: context.text.labelSmall?.copyWith(color: percent >= 100 ? danger : p.ink, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 6,
            backgroundColor: p.surfaceAlt,
            valueColor: AlwaysStoppedAnimation(percent >= 100 ? danger : color),
          ),
        ),
        if (reset != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              tr(context, 'Resets ${_resetText(context, reset.millisecondsSinceEpoch / 1000)}',
                  'Сброс ${_resetText(context, reset.millisecondsSinceEpoch / 1000)}'),
              style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5),
            ),
          ),
      ],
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
                onPressed: () => openExternalUrl(strOf(row['manage'])),
                child: Text(tr(context, 'Manage plan', 'Управлять тарифом')),
              ),
            ),
        ],
      ),
    );
  }
}

String _resetText(BuildContext context, double epochSeconds) {
  final at = DateTime.fromMillisecondsSinceEpoch((epochSeconds * 1000).toInt());
  final diff = at.difference(DateTime.now());
  if (diff.isNegative || diff.inMinutes < 1) return tr(context, 'soon', 'скоро');
  if (diff.inMinutes < 60) return tr(context, 'in ${diff.inMinutes}m', 'через ${diff.inMinutes} мин');
  if (diff.inHours < 24) return tr(context, 'in ${diff.inHours}h', 'через ${diff.inHours} ч');
  return tr(context, 'in ${diff.inDays}d', 'через ${diff.inDays} д');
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
              tr(context, 'Resets ${_resetText(context, resets)}', 'Сброс ${_resetText(context, resets)}'),
              style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5),
            ),
          ),
      ],
    );
  }
}
