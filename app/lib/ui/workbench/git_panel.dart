import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/chat_controller.dart';
import '../common/empty_view.dart';

class GitPanel extends StatefulWidget {
  const GitPanel({super.key, required this.chat});
  final ChatController chat;

  @override
  State<GitPanel> createState() => _GitPanelState();
}

class _GitPanelState extends State<GitPanel> {
  GitStatus? _status;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.chat.api.git(widget.chat.id);
      if (mounted) setState(() => _status = status);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _commitAll() async {
    final p = context.colors;
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Commit all changes', style: context.text.headlineSmall),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          decoration: InputDecoration(
            hintText: 'What changed?',
            filled: true,
            fillColor: p.surfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: const Text('Commit'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (message == null || message.isEmpty) return;
    try {
      await widget.chat.api.gitAction(widget.chat.id, 'commit-all', message: message);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _stage(GitFile file) async {
    try {
      await widget.chat.api.gitAction(widget.chat.id, file.staged ? 'unstage' : 'stage', paths: [file.path]);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (_loading) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (_error != null) {
      return EmptyView(
        icon: Icons.account_tree_outlined,
        title: 'Not a git repository',
        message: 'This project is not under git. The agent can still edit its files.',
      );
    }
    final status = _status!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.hairline, width: 0.7)),
          child: Row(
            children: [
              Icon(Icons.account_tree_rounded, size: 18, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(status.branch, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontFamily: 'JetBrainsMono', fontSize: 13)),
                    Text(status.clean ? 'Clean working tree' : '${status.files.length} changed files',
                        style: context.text.labelSmall?.copyWith(color: status.clean ? p.success : p.warning)),
                  ],
                ),
              ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18)),
            ],
          ),
        ),
        if (status.files.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...status.files.map((file) => InkWell(
                onTap: () => _stage(file),
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(6)),
                      child: Text(file.status.isEmpty ? 'M' : file.status.substring(0, 1),
                          style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w800, fontSize: 10)),
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: Text(file.path, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink))),
                    Text(file.staged ? 'staged' : 'unstaged', style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5)),
                  ],
                ),
              ))),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _commitAll,
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text('Commit all changes'),
          ),
        ],
        if (status.log.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('RECENT COMMITS', style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          ...status.log.trim().split('\n').take(10).map((line) {
            final parts = line.split('\t');
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(parts.first.length > 7 ? parts.first.substring(0, 7) : parts.first,
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.accent)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(parts.length > 3 ? parts.sublist(3).join(' ') : line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 10.5)),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
