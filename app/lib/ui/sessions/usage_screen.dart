import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';

class UsageScreen extends StatefulWidget {
  const UsageScreen({super.key});

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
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
      if (api == null) throw StateError(tr(context, 'Not connected', 'Нет подключения'));
      final data = await api.workbenchGet('usage');
      if (!mounted) return;
      setState(() => _rows = asList(data['items']).map(asMap).toList());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final total = _rows.fold<double>(0, (sum, row) => sum + (double.tryParse('${row['cost'] ?? 0}') ?? 0));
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
                  Text(tr(context, 'Usage', 'Расход'), style: context.text.headlineMedium),
                  const Spacer(),
                  IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 20)),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _error != null
                      ? EmptyView(icon: Icons.insights_outlined, title: tr(context, 'Could not load usage', 'Не удалось загрузить расход'), message: _error)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(18)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(tr(context, 'TOTAL SPEND', 'ВСЕГО ПОТРАЧЕНО'), style: context.text.labelSmall?.copyWith(color: p.bg.withValues(alpha: 0.55), letterSpacing: 1.1)),
                                        const SizedBox(height: 4),
                                        Text('\$${total.toStringAsFixed(4)}', style: context.text.headlineMedium?.copyWith(color: p.bg, fontFamily: 'JetBrainsMono')),
                                      ],
                                    ),
                                  ),
                                  Text(tr(context, '${_rows.length} sessions', 'Сессий: ${_rows.length}'), style: context.text.labelSmall?.copyWith(color: p.bg.withValues(alpha: 0.6))),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (_rows.isEmpty)
                              EmptyView(icon: Icons.receipt_long_outlined, title: tr(context, 'Nothing spent yet', 'Пока ничего не потрачено'), message: tr(context, 'Token counts and cost appear after the first turn.', 'Токены и стоимость появятся после первого хода.'))
                            else
                              ..._rows.map((row) {
                                final cost = double.tryParse('${row['cost'] ?? 0}') ?? 0;
                                final known = row['cost_known'] != false;
                                final busy = row['busy'] == true;
                                final input = intOf(row['input']);
                                final output = intOf(row['output']);
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.hairline, width: 0.6)),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: busy ? p.accent : (row['status'] == 'error' ? p.danger : p.faint),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(strOf(row['title'], tr(context, 'Untitled', 'Без названия')), maxLines: 1, overflow: TextOverflow.ellipsis,
                                                style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                                            Text(
                                              [
                                                if (strOf(row['model']).isNotEmpty) strOf(row['model']),
                                                if (!known) tr(context, 'cost unknown', 'стоимость неизвестна') else tr(context, '${compactTokens(input)} in · ${compactTokens(output)} out', '${compactTokens(input)} вход · ${compactTokens(output)} выход'),
                                              ].join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 10),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(known ? '\$${cost.toStringAsFixed(cost > 0 && cost < 0.01 ? 4 : 2)}' : '—',
                                          style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink)),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
