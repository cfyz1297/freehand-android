import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';

class WorkspacesScreen extends StatefulWidget {
  const WorkspacesScreen({super.key});

  @override
  State<WorkspacesScreen> createState() => _WorkspacesScreenState();
}

class _WorkspacesScreenState extends State<WorkspacesScreen> {
  List<Map<String, dynamic>> _rows = const [];
  int _free = 0;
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
      final data = await api.workbenchGet('workspaces');
      if (!mounted) return;
      setState(() {
        _rows = asList(data['items']).map(asMap).toList();
        _free = intOf(data['free']);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clean(Map<String, dynamic> row) async {
    final p = context.colors;
    final id = strOf(row['id']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Remove workspace?', 'Удалить workspace?'), style: context.text.headlineSmall),
        content: Text(
          tr(context, 'Temporary worktree $id and its files are deleted. Conversations must be trashed first.',
              'Временный worktree $id и его файлы будут удалены. Разговоры сначала нужно убрать в корзину.'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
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
    final app = context.read<AppState>();
    try {
      await app.api?.workbenchAction('cleanup', {'id': id, 'confirm': id});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Workspaces', 'Workspaces')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 20))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
              ? EmptyView(icon: Icons.workspaces_outline, title: tr(context, 'Could not load workspaces', 'Не удалось загрузить workspaces'), message: _error)
              : _rows.isEmpty
                  ? EmptyView(
                      icon: Icons.workspaces_outline,
                      title: tr(context, 'No temporary workspaces', 'Временных workspaces нет'),
                      message: tr(context, 'Freehand creates them for worktree conversations. ${fileSize(_free)} free.',
                          'Freehand создаёт их для worktree-разговоров. Свободно ${fileSize(_free)}.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                      itemBuilder: (context, index) {
                        final row = _rows[index];
                        final owners = asList(row['owners']).length;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Icon(Icons.workspaces_outline, size: 19, color: p.muted),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(strOf(row['id']), style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink)),
                                    Text(
                                      tr(context,
                                          '${fileSize(intOf(row['bytes']))} · ${intOf(row['files'])} files · $owners sessions',
                                          '${fileSize(intOf(row['bytes']))} · файлов: ${intOf(row['files'])} · сессий: $owners'),
                                      style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: tr(context, 'Delete workspace', 'Удалить workspace'),
                                onPressed: () => _clean(row),
                                icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}
