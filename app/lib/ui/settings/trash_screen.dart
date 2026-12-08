import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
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
      final data = await api.workbenchGet('trash');
      if (!mounted) return;
      setState(() => _rows = asList(data['items']).map(asMap).toList());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _restore(String id) async {
    final app = context.read<AppState>();
    try {
      await app.api?.workbenchAction('restore', {'id': id});
      await app.refresh();
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _purge(String id, String title) async {
    final p = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete forever?', style: context.text.headlineSmall),
        content: Text('"$title" and its context are removed from this phone. This cannot be undone.',
            style: context.text.bodySmall?.copyWith(color: p.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final app = context.read<AppState>();
    try {
      await app.api?.workbenchAction('purge', {'id': id, 'confirm': id});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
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
                  Text('Trash', style: context.text.headlineMedium),
                  const Spacer(),
                  IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 20)),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _error != null
                      ? EmptyView(icon: Icons.delete_outline_rounded, title: 'Could not open Trash', message: _error)
                      : _rows.isEmpty
                          ? const EmptyView(icon: Icons.delete_outline_rounded, title: 'Trash is empty', message: 'Deleted conversations rest here until you restore them or remove them for good.')
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: _rows.length,
                              separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                              itemBuilder: (context, index) {
                                final row = _rows[index];
                                final id = strOf(row['id']);
                                final title = strOf(row['title'], 'Untitled');
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                            Text(
                                              [
                                                if (strOf(row['cwd']).isNotEmpty) pathName(strOf(row['cwd'])),
                                                relativeTime(dateOf(row['updated'])),
                                              ].join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 10),
                                            ),
                                          ],
                                        ),
                                      ),
                                      TextButton(onPressed: () => _restore(id), child: const Text('Restore')),
                                      IconButton(
                                        onPressed: () => _purge(id, title),
                                        icon: Icon(Icons.delete_forever_rounded, size: 19, color: p.danger),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
