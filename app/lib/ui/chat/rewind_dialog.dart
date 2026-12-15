import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

enum RewindDecision { cancel, conversationOnly, revertFiles, revertAnyway }

Future<RewindDecision> showRewindConfirmDialog({
  required BuildContext context,
  required Map<String, dynamic>? preview,
  String? error,
}) async {
  final result = await showDialog<RewindDecision>(
    context: context,
    builder: (context) => _RewindDialog(preview: preview, error: error),
  );
  return result ?? RewindDecision.cancel;
}

class _RewindDialog extends StatefulWidget {
  const _RewindDialog({required this.preview, this.error});

  final Map<String, dynamic>? preview;
  final String? error;

  @override
  State<_RewindDialog> createState() => _RewindDialogState();
}

class _RewindDialogState extends State<_RewindDialog> {
  late final bool _previewFailed;
  late final List<Map<String, dynamic>> _files;
  late final String _off;
  late final int _conflicts;
  late bool _revert;
  late final bool _revertDisabled;

  @override
  void initState() {
    super.initState();
    _previewFailed = (widget.error ?? '').isNotEmpty;
    _files = asList(widget.preview?['files']).map(asMap).toList();
    _off = strOf(widget.preview?['off']);
    _conflicts = _files.where((file) => boolOf(file['conflict'])).length;
    _revert = _previewFailed || (_files.isNotEmpty && _off.isEmpty);
    _revertDisabled = !_previewFailed && (_files.isEmpty || _off.isNotEmpty);
  }

  RewindDecision get _decision {
    if (!_revert) return RewindDecision.conversationOnly;
    return _conflicts > 0 ? RewindDecision.revertAnyway : RewindDecision.revertFiles;
  }

  String _status(BuildContext context) {
    if (_previewFailed) {
      return tr(context,
          'File preview unavailable. Your selection has not changed; the files are checked again when you confirm.',
          'Предпросмотр файлов недоступен. Выбор не изменён; при подтверждении файлы проверятся ещё раз.');
    }
    if (_off.isNotEmpty) return _off;
    if (_conflicts > 0) {
      return tr(context,
          '$_conflicts ${_conflicts == 1 ? 'file' : 'files'} also changed after the agent edited '
              '${_conflicts == 1 ? 'it' : 'them'}, in the same places. Reverting replaces those changes; '
              'you can put them back afterwards.',
          '$_conflicts файл(ов) тоже изменены после правок агента в тех же местах. Откат заменит эти '
              'изменения; потом их можно вернуть.');
    }
    if (_files.isEmpty) {
      return tr(context, 'No file changes to revert.', 'Нет изменений файлов для отката.');
    }
    return tr(context, '${_files.length} file(s) will be restored.', 'Будет восстановлено файлов: ${_files.length}.');
  }

  String _fileMark(BuildContext context, Map<String, dynamic> file) {
    if (boolOf(file['conflict'])) {
      return tr(context, 'Overwrites your changes', 'Затрёт твои изменения');
    }
    if (boolOf(file['kept'])) return tr(context, 'Keeps your changes', 'Сохранит твои изменения');
    final status = strOf(file['status']);
    if (status == 'A') return tr(context, 'Delete', 'Удалить');
    if (status == 'D') return tr(context, 'Restore', 'Восстановить');
    if (boolOf(file['binary'])) return tr(context, 'Restore', 'Восстановить');
    final added = intOf(file['added']);
    final deleted = intOf(file['deleted']);
    if (added > 0 || deleted > 0) return '+$added  −$deleted';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final label = _conflicts > 0 && _revert && !_revertDisabled
        ? tr(context, 'Revert anyway', 'Всё равно откатить')
        : tr(context, 'Confirm', 'Подтвердить');
    return AlertDialog(
      backgroundColor: p.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(tr(context, 'Confirm Undo', 'Подтвердить откат'), style: context.text.headlineSmall),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(context, 'The conversation will go back to before this message.', 'Разговор вернётся к состоянию до этого сообщения.'),
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _revert,
                onChanged: _revertDisabled ? null : (value) => setState(() => _revert = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: p.accent,
                title: Text(tr(context, 'Revert file changes', 'Вернуть изменения файлов'), style: context.text.bodySmall),
                subtitle: Text(
                  tr(context, 'Only files this conversation touched', 'Только файлы, которых касался этот разговор'),
                  style: context.text.labelSmall?.copyWith(color: p.faint),
                ),
              ),
              if (_files.isNotEmpty) ...[
                const SizedBox(height: 4),
                for (final file in _files)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            strOf(file['path']),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _fileMark(context, file),
                          style: context.text.labelSmall?.copyWith(
                            color: boolOf(file['conflict']) ? p.danger : p.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (_previewFailed)
                Text('${widget.error}', style: context.text.labelSmall?.copyWith(color: p.danger, fontSize: 10)),
              const SizedBox(height: 10),
              Text(_status(context), style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.45)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, RewindDecision.cancel), child: Text(tr(context, 'Cancel', 'Отмена'))),
        FilledButton(
          onPressed: () => Navigator.pop(context, _decision),
          style: FilledButton.styleFrom(
            backgroundColor: _revert && _conflicts > 0 && !_revertDisabled ? p.danger : p.ink,
            foregroundColor: p.bg,
          ),
          child: Text(label),
        ),
      ],
    );
  }
}
