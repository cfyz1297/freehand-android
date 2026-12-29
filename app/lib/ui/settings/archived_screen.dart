import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';

class ArchivedScreen extends StatefulWidget {
  const ArchivedScreen({super.key});

  @override
  State<ArchivedScreen> createState() => _ArchivedScreenState();
}

class _ArchivedScreenState extends State<ArchivedScreen> {
  bool _loading = true;
  String? _error;
  List<SessionRow> _rows = const [];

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
      final app = context.read<AppState>();
      final api = app.api;
      final overview = app.overview;
      if (api == null || overview == null) throw StateError('Not connected');
      final groups = overview.groups;
      final all = <SessionRow>[];
      for (final group in groups) {
        all.addAll(await api.archived(project: group.path, noProject: group.path == null));
      }
      all.sort((a, b) => (b.asked ?? DateTime(0)).compareTo(a.asked ?? DateTime(0)));
      if (mounted) setState(() => _rows = all);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _restore(SessionRow row) async {
    final app = context.read<AppState>();
    await app.api?.flag(row.id, 'archived', false);
    await app.refresh();
    if (!mounted) return;
    await _load();
  }

  Future<void> _delete(SessionRow row) async {
    final p = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Move to Trash?', 'Переместить в корзину?'), style: context.text.headlineSmall),
        content: Text(tr(context,
                'The conversation leaves the archive and can be restored from Settings → Trash. Project files stay untouched.',
                'Разговор уйдёт из архива и его можно будет восстановить в Настройки → Корзина. Файлы проекта не изменятся.'),
            style: context.text.bodySmall?.copyWith(color: p.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
            child: Text(tr(context, 'Delete', 'Удалить')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<AppState>().deleteSession(row.id);
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Archived conversations', 'Архив разговоров')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 20))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
              ? EmptyView(icon: Icons.error_outline_rounded, title: tr(context, 'Could not load the archive', 'Не удалось загрузить архив'), message: _error)
              : _rows.isEmpty
                  ? EmptyView(
                      icon: Icons.archive_outlined,
                      title: tr(context, 'Nothing archived', 'Архив пуст'),
                      message: tr(context, 'Archived conversations stay here until you restore or delete them.',
                          'Архивные разговоры остаются здесь, пока их не восстановишь или не удалишь.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                      itemBuilder: (context, index) {
                        final row = _rows[index];
                        return Pressable(
                          onTap: () => _restore(row),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(row.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                      Text(
                                          tr(context, '${row.project} · ${relativeTime(row.asked ?? row.updated)} ago',
                                              '${row.project} · ${relativeTime(row.asked ?? row.updated)} назад'),
                                          style: context.text.labelSmall?.copyWith(color: p.faint)),
                                    ],
                                  ),
                                ),
                                TextButton(onPressed: () => _restore(row), child: Text(tr(context, 'Restore', 'Восстановить'))),
                                IconButton(
                                  onPressed: () => _delete(row),
                                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                                  tooltip: tr(context, 'Delete', 'Удалить'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
