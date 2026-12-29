import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/chat_controller.dart';
import '../common/empty_view.dart';
import '../common/controlled_dialog.dart';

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
    if (!mounted) return;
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

  Future<Map<String, dynamic>?> _git(String action,
      {String? branch, String? message, List<String> paths = const [], bool confirm = false, Map<String, Object?> extra = const {}}) async {
    try {
      final result = await widget.chat.api.gitAction(widget.chat.id, action,
          branch: branch, message: message, paths: paths, confirm: confirm, extra: extra);
      if (!mounted) return null;
      await _load();
      return result;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return null;
    }
  }

  Future<bool> _ask(String title, String body) async {
    final p = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: context.text.headlineSmall),
        content: Text(body, style: context.text.bodySmall?.copyWith(color: p.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Continue', 'Продолжить')),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _commitAll() async {
    final p = context.colors;
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (context) => ControlledDialog(
        controllers: [controller],
        child: AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Commit all changes', 'Закоммитить все изменения'), style: context.text.headlineSmall),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          decoration: InputDecoration(
            hintText: tr(context, 'What changed?', 'Что изменилось?'),
            filled: true,
            fillColor: p.surfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Commit', 'Закоммитить')),
          ),
        ],
        ),
      ),
    );
    if (message == null || message.isEmpty) return;
    await _git('commit-all', message: message);
  }

  Future<void> _showBranches(GitStatus status) async {
    final p = context.colors;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
              child: Row(
                children: [
                  Expanded(child: Text(tr(context, 'Branches', 'Ветки'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final branch in status.branches)
                    ListTile(
                      leading: Icon(branch == status.branch ? Icons.check_circle_rounded : Icons.account_tree_outlined,
                          size: 19, color: branch == status.branch ? p.accent : p.muted),
                      title: Text(branch, style: context.text.bodyMedium),
                      onTap: branch == status.branch ? null : () => Navigator.pop(context, 'switch:$branch'),
                    ),
                  const Divider(height: 18),
                  ListTile(
                    leading: Icon(Icons.add_rounded, size: 19, color: p.accent),
                    title: Text(tr(context, 'New branch', 'Новая ветка'), style: context.text.bodyMedium),
                    onTap: () => Navigator.pop(context, 'new'),
                  ),
                  ListTile(
                    leading: Icon(Icons.call_split_rounded, size: 19, color: p.muted),
                    title: Text(tr(context, 'New worktree', 'Новый worktree'), style: context.text.bodyMedium),
                    onTap: () => Navigator.pop(context, 'worktree'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice.startsWith('switch:')) {
      await _git('switch', branch: choice.substring(7));
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => ControlledDialog(
        controllers: [controller],
        child: AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(choice == 'new' ? tr(context, 'New branch', 'Новая ветка') : tr(context, 'New worktree', 'Новый worktree'), style: context.text.headlineSmall),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: tr(context, 'branch-name', 'имя-ветки'),
            filled: true,
            fillColor: p.surfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Create', 'Создать')),
          ),
        ],
        ),
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final result = await _git(choice == 'new' ? 'branch' : 'worktree-add', branch: name);
    if (choice == 'worktree' && result != null && mounted) {
      final path = strOf(result['path']);
      if (path.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Worktree: $path')));
      }
    }
  }

  Future<void> _showDiff(GitFile file) async {
    final p = context.colors;
    Map<String, dynamic> patch;
    try {
      patch = await widget.chat.api.workbenchAction('git-diff', {
        'session': widget.chat.id,
        'path': file.path,
        'staged': file.staged ? '1' : '0',
        'untracked': file.index == '?' ? '1' : '0',
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return;
    }
    final text = strOf(patch['patch']);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text(file.path, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(14)),
                child: SingleChildScrollView(
                  child: SelectableText(text.isEmpty ? tr(context, 'No textual changes.', 'Текстовых изменений нет.') : text,
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.5, color: p.ink)),
                ),
              ),
            ),
            if (boolOf(patch['cut']))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(tr(context, 'Diff is truncated.', 'Дифф обрезан.'), style: context.text.labelSmall?.copyWith(color: p.warning)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeWorktree(String path) async {
    if (!await _ask(
        tr(context, 'Remove worktree?', 'Удалить worktree?'),
        tr(context, 'The working tree at $path is deleted. Its branch stays.',
            'Рабочая копия в $path будет удалена. Ветка останется.'))) {
      return;
    }
    await _git('worktree-remove', confirm: true, extra: {'path': path});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (_loading && _status == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (_error != null) {
      return EmptyView(
        icon: Icons.account_tree_outlined,
        title: tr(context, 'Not a git repository', 'Это не git-репозиторий'),
        message: tr(context, 'This project is not under git. The agent can still edit its files.',
            'Этот проект не под git. Агент всё равно может менять его файлы.'),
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
                child: InkWell(
                  onTap: () => _showBranches(status),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(status.branch.isEmpty ? tr(context, 'detached', 'без ветки') : status.branch,
                                style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, fontFamily: 'JetBrainsMono', fontSize: 13)),
                          ),
                          const SizedBox(width: 3),
                          Icon(Icons.expand_more_rounded, size: 15, color: p.muted),
                        ],
                      ),
                      Text(
                        status.clean ? tr(context, 'Clean working tree', 'Рабочая копия чиста') : tr(context, '${status.files.length} changed files', 'Изменено файлов: ${status.files.length}'),
                        style: context.text.labelSmall?.copyWith(color: status.clean ? p.success : p.warning),
                      ),
                    ],
                  ),
                ),
              ),
              if (status.upstream.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    [if (status.ahead > 0) '↑${status.ahead}', if (status.behind > 0) '↓${status.behind}'].join(' '),
                    style: context.text.labelSmall?.copyWith(color: p.muted),
                  ),
                ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18)),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, size: 19, color: p.muted),
                color: p.bg,
                onSelected: (value) async {
                  final confirm = const {'fetch', 'pull', 'push'}.contains(value);
                  if (confirm && !await _ask('$value?', tr(context, 'Run git $value in this project?', 'Запустить git $value в этом проекте?'))) return;
                  await _git(value, confirm: confirm);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'fetch', child: Text('Fetch')),
                  const PopupMenuItem(value: 'pull', child: Text('Pull')),
                  const PopupMenuItem(value: 'push', child: Text('Push')),
                  PopupMenuItem(value: 'stash', child: Text(tr(context, 'Stash changes', 'Спрятать изменения'))),
                  PopupMenuItem(value: 'stash-pop', child: Text(tr(context, 'Pop stash', 'Достать stash'))),
                ],
              ),
            ],
          ),
        ),
        if (status.files.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...status.files.map((file) => InkWell(
                onTap: () => _showDiff(file),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(6)),
                        child: Text(file.code.isEmpty ? 'M' : file.code.substring(0, 1),
                            style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w800, fontSize: 10)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(file.path, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink)),
                      ),
                      Text(file.staged ? tr(context, 'staged', 'в индексе') : tr(context, 'working tree', 'рабочая копия'), style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5)),
                      IconButton(
                        onPressed: () => _stage(file),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(file.staged ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            size: 18, color: file.staged ? p.success : p.faint),
                      ),
                    ],
                  ),
                ),
              )),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _commitAll,
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
            icon: const Icon(Icons.check_rounded, size: 17),
            label: Text(tr(context, 'Commit all changes', 'Закоммитить все изменения')),
          ),
        ],
        if (status.worktrees.length > 1) ...[
          const SizedBox(height: 22),
          Text(tr(context, 'Worktrees', 'Worktree'), style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
          const SizedBox(height: 6),
          ...status.worktrees.map(asMap).where((w) {
            final path = strOf(w['worktree']);
            return path.isNotEmpty && path != status.root && w['bare'] != true;
          }).map((w) {
            final path = strOf(w['worktree']);
            return Row(
              children: [
                Icon(Icons.call_split_rounded, size: 16, color: p.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(w['branch']).isEmpty ? tr(context, 'detached', 'без ветки') : strOf(w['branch']),
                          style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                      Text(path, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _removeWorktree(path),
                  icon: Icon(Icons.delete_outline_rounded, size: 17, color: p.danger),
                ),
              ],
            );
          }),
        ],
        if (status.log.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(tr(context, 'Recent commits', 'Недавние коммиты'), style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
          const SizedBox(height: 6),
          ...status.log.split('\n').where((line) => line.trim().isNotEmpty).take(8).map((line) {
            final parts = line.split('\t');
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(parts.first, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.accent)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(parts.length > 3 ? parts.sublist(3).join(' ') : line,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.muted)),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _stage(GitFile file) async {
    await _git(file.staged ? 'unstage' : 'stage', paths: [file.path]);
  }
}
