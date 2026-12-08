import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/chat_timeline.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/chat_controller.dart';
import '../common/pressable.dart';

Future<void> showSessionSheet(BuildContext context, {required AppState app, required ChatController chat}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _SessionSheet(app: app, chat: chat),
  );
}

class _SessionSheet extends StatefulWidget {
  const _SessionSheet({required this.app, required this.chat});
  final AppState app;
  final ChatController chat;

  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  bool _busy = false;

  ChatController get chat => widget.chat;
  SessionState? get state => chat.state;

  Future<T?> _guard<T>(Future<T> Function() action) async {
    setState(() => _busy = true);
    try {
      return await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final s = state;
    final pinned = s?.pinned ?? chat.session.pinned;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(chat.session.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.headlineMedium),
                ),
                if (_busy) SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [if (chat.session.project.isNotEmpty) chat.session.project, if (s != null) _ago(s), if (s?.model.isNotEmpty == true) s!.model]
                  .where((e) => e.isNotEmpty)
                  .join(' · '),
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _Fact(label: tr(context, 'context', 'контекст'), value: '${compactTokens(s?.contextTokens)}${s?.contextWindow != null ? ' / ${compactTokens(s!.contextWindow)}' : ''}'),
                _Fact(label: tr(context, 'cost', 'стоимость'), value: s?.cost.isNotEmpty == true ? s!.cost : '—'),
                _Fact(label: tr(context, 'calls', 'вызовы'), value: '${s?.modelCalls ?? 0}'),
                _Fact(label: tr(context, 'commands', 'команды'), value: '${s?.commands ?? 0}'),
              ],
            ),
            const SizedBox(height: 16),
            _Action(
              icon: Icons.drive_file_rename_outline_rounded,
              label: tr(context, 'Rename', 'Переименовать'),
              onTap: _busy ? null : () => _rename(context),
            ),
            _Action(
              icon: pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              label: pinned ? 'Unpin conversation' : 'Pin conversation',
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        await widget.app.pinSession(chat.session, !pinned);
                        if (context.mounted) Navigator.pop(context);
                      }),
            ),
            _Action(
              icon: Icons.call_split_rounded,
              label: tr(context, 'Branch from here', 'Ветка отсюда'),
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        final id = await widget.app.api!.branch(chat.id, -1);
                        await widget.app.refresh();
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Branched into $id')));
                        }
                      }),
            ),
            _Action(
              icon: Icons.undo_rounded,
              label: tr(context, 'Undo the last turn', 'Отменить последний ход'),
              onTap: _busy ? null : () => _undo(context),
            ),
            _Action(
              icon: Icons.history_rounded,
              label: tr(context, 'Rewind to a message', 'Откатиться к сообщению'),
              onTap: _busy ? null : () => _rewind(context),
            ),
            _Action(
              icon: Icons.account_tree_rounded,
              label: tr(context, 'View the model\'s context', 'Контекст модели'),
              onTap: _busy ? null : () => _context(context),
            ),
            _Action(
              icon: Icons.copy_all_rounded,
              label: tr(context, 'Copy as Markdown', 'Скопировать как Markdown'),
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        final md = await widget.app.api!.exportMarkdown(chat.id);
                        await Clipboard.setData(ClipboardData(text: md));
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Conversation copied')));
                        }
                      }),
            ),
            _Action(
              icon: Icons.ios_share_rounded,
              label: tr(context, 'Share as Markdown', 'Поделиться Markdown'),
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        final md = await widget.app.api!.exportMarkdown(chat.id);
                        await Share.share(md, subject: chat.session.displayTitle);
                      }),
            ),
            _Action(
              icon: Icons.html_rounded,
              label: tr(context, 'Share as HTML', 'Поделиться HTML'),
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        final html = await widget.app.api!.exportHtml(chat.id);
                        await Share.shareXFiles([
                          XFile.fromData(utf8.encode(html), name: 'freehand.html', mimeType: 'text/html'),
                        ], subject: chat.session.displayTitle);
                      }),
            ),
            _Action(
              icon: Icons.archive_outlined,
              label: tr(context, 'Archive', 'В архив'),
              onTap: _busy
                  ? null
                  : () => _guard(() async {
                        await widget.app.archiveSession(chat.id);
                        if (context.mounted) Navigator.pop(context);
                      }),
            ),
            _Action(
              icon: Icons.delete_outline_rounded,
              label: tr(context, 'Delete conversation', 'Удалить разговор'),
              danger: true,
              onTap: _busy ? null : () => _delete(context),
            ),
          ],
        ),
      ),
    );
  }

  String _ago(SessionState s) {
    final at = s.since;
    if (at == null) return '';
    return '${relativeTime(at)} ago';
  }

  Future<void> _undo(BuildContext context) async {
    await _guard(() async {
      await widget.app.api!.undo(chat.id);
      await chat.refresh();
      await widget.app.refresh();
      if (context.mounted) Navigator.pop(context);
    });
  }

  Future<void> _rewind(BuildContext context) async {
    final messages = chat.timeline.entries.whereType<UserEntry>().where((e) => e.n != null).toList();
    if (messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('There is nothing to rewind yet')));
      return;
    }
    final p = context.colors;
    final choice = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        var withCode = true;
        return StatefulBuilder(builder: (context, setState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 18),
                  Text(tr(context, 'Rewind to', 'Откатиться к'), style: context.text.headlineMedium),
                  const SizedBox(height: 6),
                  Text(tr(context, 'Everything after the chosen message is removed from the conversation.', 'Всё после выбранного сообщения будет удалено из разговора.'),
                      style: context.text.bodySmall?.copyWith(color: p.muted)),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        return Pressable(
                          onTap: () => Navigator.pop(context, (message.n!, withCode ? 'both' : 'conversation')),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Text('${message.n! + 1}', style: context.text.labelSmall?.copyWith(color: p.faint)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(message.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.ink)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  CheckboxListTile(
                    value: withCode,
                    onChanged: (v) => setState(() => withCode = v ?? true),
                    contentPadding: EdgeInsets.zero,
                    activeColor: p.accent,
                    title: Text(tr(context, 'Also revert file changes', 'Вернуть и изменения файлов'), style: context.text.bodySmall),
                    subtitle: Text(tr(context, 'Only files this conversation touched', 'Только файлы этого разговора'), style: context.text.labelSmall?.copyWith(color: p.faint)),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
    if (choice == null) return;
    final (n, what) = choice;
    await _guard(() async {
      await widget.app.api!.rewind(chat.id, n, what: what);
      await chat.refresh();
      await widget.app.refresh();
      if (context.mounted) Navigator.pop(context);
    });
  }

  Future<void> _context(BuildContext context) async {
    final data = await _guard(() => widget.app.api!.context(chat.id));
    if (data == null || !context.mounted) return;
    final p = context.colors;
    final text = strOf(data['text']).isNotEmpty
        ? strOf(data['text'])
        : const JsonEncoder.withIndent('  ').convert(data);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.86,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
              child: Row(
                children: [
                  Expanded(child: Text(tr(context, 'Model context', 'Контекст модели'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(14)),
                child: SingleChildScrollView(
                  child: SelectableText(text, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.5, color: p.ink)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final controller = TextEditingController(text: chat.session.title);
    final p = context.colors;
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Rename conversation', 'Переименовать разговор'), style: context.text.headlineSmall),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: p.surfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Save', 'Сохранить')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty) return;
    await _guard(() async {
      await widget.app.renameSession(chat.id, title);
      if (context.mounted) Navigator.pop(context);
    });
  }

  Future<void> _delete(BuildContext context) async {
    final p = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Delete this conversation?', 'Удалить этот разговор?'), style: context.text.headlineSmall),
        content: Text(tr(context, 'The conversation moves to the trash. Files it changed stay in the project.', 'Разговор переедет в корзину. Изменённые файлы останутся в проекте.'),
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
    if (confirmed != true) return;
    await _guard(() async {
      await widget.app.deleteSession(chat.id);
      if (context.mounted) Navigator.pop(context);
    });
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: context.text.labelSmall?.copyWith(color: p.faint)),
          const SizedBox(width: 6),
          Text(value, style: context.text.labelMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 19, color: danger ? p.danger : p.muted),
            const SizedBox(width: 13),
            Expanded(
              child: Text(label, style: context.text.bodyMedium?.copyWith(color: danger ? p.danger : p.ink)),
            ),
            Icon(Icons.chevron_right_rounded, size: 17, color: p.faint),
          ],
        ),
      ),
    );
  }
}
