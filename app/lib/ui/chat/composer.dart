import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/motion.dart';
import '../../core/feedback.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../common/pressable.dart';

class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onStop,
    required this.busy,
    required this.model,
    required this.effort,
    required this.projectName,
    required this.onModelTap,
    required this.onProjectTap,
    required this.onAttach,
    this.onVoice,
    this.listening = false,
    this.enterSends = false,
    this.commands = const [],
    this.files = const [],
    this.onQueryFiles,
    this.enabled = true,
    this.hint = 'Ask anything, or describe a task',
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final void Function(String text, String mode) onSend;
  final VoidCallback onStop;
  final bool busy;
  final String model;
  final String effort;
  final String projectName;
  final VoidCallback onModelTap;
  final VoidCallback onProjectTap;
  final VoidCallback onAttach;
  final VoidCallback? onVoice;
  final bool listening;
  final bool enterSends;
  final List<SlashCommand> commands;
  final List<String> files;
  final ValueChanged<String>? onQueryFiles;
  final bool enabled;
  final String hint;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  String _mode = 'steer';
  String? _panel; // slash | files
  int _lastEscape = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final value = widget.controller.text;
    final panel = value.startsWith('/') && !value.contains('\n') ? 'slash' : null;
    final at = value.lastIndexOf('@');
    final filePanel = at >= 0 && !value.substring(at).contains(' ') && !value.substring(at).contains('\n') ? 'files' : null;
    final next = panel ?? filePanel;
    if (next != _panel) {
      setState(() => _panel = next);
    }
    if (filePanel != null) {
      widget.onQueryFiles?.call(value.substring(at + 1));
    }
    setState(() {});
  }

  bool get _canSend => widget.enabled && widget.controller.text.trim().isNotEmpty;

  Future<void> _pickMode() async {
    final p = context.colors;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(tr(context, 'Send mode', 'Режим отправки'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            for (final entry in const [
              ('steer', 'Steer the running turn', 'Направить текущий ход'),
              ('interrupt', 'Interrupt and send', 'Прервать и отправить'),
              ('queue', 'Queue after this turn', 'В очередь после хода'),
            ])
              ListTile(
                leading: Icon(
                  entry.$1 == 'interrupt' ? Icons.stop_circle_outlined : (entry.$1 == 'queue' ? Icons.low_priority_rounded : Icons.arrow_upward_rounded),
                  size: 19,
                  color: entry.$1 == _mode ? p.accent : p.muted,
                ),
                title: Text(tr(context, entry.$2, entry.$3), style: context.text.bodyMedium),
                trailing: entry.$1 == _mode ? Icon(Icons.check_rounded, color: p.accent) : null,
                onTap: () => Navigator.pop(context, entry.$1),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _mode = chosen);
  }

  void _send() {
    if (!_canSend) return;
    if (AppFeedback.haptics) HapticFeedback.lightImpact();
    if (AppFeedback.sounds) SystemSound.play(SystemSoundType.click);
    widget.onSend(widget.controller.text.trim(), _mode);
    widget.controller.clear();
    setState(() => _panel = null);
  }

  void _newline() {
    final value = widget.controller.value;
    final start = value.selection.start >= 0 ? value.selection.start : value.text.length;
    final end = value.selection.end >= 0 ? value.selection.end : value.text.length;
    widget.controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, '\n'),
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.enter, control: true): _send,
      const SingleActivator(LogicalKeyboardKey.enter, meta: true): _send,
      const SingleActivator(LogicalKeyboardKey.escape): () {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - _lastEscape < 500) {
          _lastEscape = 0;
          widget.onStop();
        } else {
          _lastEscape = now;
        }
      },
    };
    if (widget.enterSends) {
      shortcuts[const SingleActivator(LogicalKeyboardKey.enter)] = _send;
      shortcuts[const SingleActivator(LogicalKeyboardKey.enter, shift: true)] = _newline;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_panel == 'slash' && widget.commands.isNotEmpty)
            _SuggestionPanel(
              items: widget.commands
                  .where((c) => '/${c.name}'.startsWith(widget.controller.text.split(' ').first))
                  .map((c) => _PanelItem(
                        icon: Icons.bolt_rounded,
                        title: '/${c.name}',
                        subtitle: c.description,
                        onTap: () {
                          widget.controller.text = '/${c.name} ';
                          widget.controller.selection = TextSelection.collapsed(offset: widget.controller.text.length);
                          setState(() => _panel = null);
                          widget.focusNode.requestFocus();
                        },
                      ))
                  .toList(),
            ),
          if (_panel == 'files' && widget.files.isNotEmpty)
            _SuggestionPanel(
              items: widget.files.take(8).map((f) => _PanelItem(
                    icon: Icons.insert_drive_file_outlined,
                    title: f,
                    onTap: () {
                      final value = widget.controller.text;
                      final at = value.lastIndexOf('@');
                      widget.controller.text = '${value.substring(0, at)}@$f ';
                      widget.controller.selection = TextSelection.collapsed(offset: widget.controller.text.length);
                      setState(() => _panel = null);
                      widget.focusNode.requestFocus();
                    },
                  )).toList(),
            ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.composer),
              border: Border.all(color: p.hairline, width: 0.8),
              boxShadow: [BoxShadow(color: p.shadow, blurRadius: 22, offset: const Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
                  child: CallbackShortcuts(
                    bindings: shortcuts,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      enabled: widget.enabled,
                      minLines: 1,
                      maxLines: 8,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.multiline,
                      style: context.text.bodyLarge?.copyWith(fontSize: 15.5, height: 1.45),
                      cursorColor: p.accent,
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(bottom: 10),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _RoundIcon(
                        icon: Icons.add_rounded,
                        tooltip: tr(context, 'Attach an image', 'Прикрепить изображение'),
                        onTap: widget.onAttach,
                      ),
                      if (widget.onVoice != null) ...[
                        const SizedBox(width: 2),
                        _RoundIcon(
                          icon: widget.listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                          tooltip: widget.listening
                              ? tr(context, 'Listening…', 'Слушаю…')
                              : tr(context, 'Voice input', 'Голосовой ввод'),
                          onTap: widget.onVoice!,
                        ),
                      ],
                      const SizedBox(width: 2),
                      Flexible(
                        child: Pressable(
                          onTap: widget.onProjectTap,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.folder_outlined, size: 13, color: p.faint),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    widget.projectName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.labelMedium?.copyWith(color: p.muted, fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_canSend && widget.busy)
                        _RoundIcon(
                          icon: _mode == 'queue' ? Icons.low_priority_rounded : Icons.arrow_upward_rounded,
                          tooltip: _mode == 'queue'
                              ? tr(context, 'Queue after this turn', 'В очередь после этого хода')
                              : _mode == 'interrupt'
                                  ? tr(context, 'Interrupt and send', 'Прервать и отправить')
                                  : tr(context, 'Steer the running turn', 'Направить текущий ход'),
                          onTap: _send,
                          onLongPress: _pickMode,
                          filled: false,
                        ),
                      _RoundIcon(
                        icon: Icons.auto_awesome_rounded,
                        tooltip: tr(context, 'Model and reasoning', 'Модель и рассуждения'),
                        onTap: widget.onModelTap,
                        filled: false,
                      ),
                      const SizedBox(width: 4),
                      if (widget.busy)
                        _SendButton(
                          icon: Icons.stop_rounded,
                          tooltip: tr(context, 'Stop', 'Остановить'),
                          onTap: widget.onStop,
                          danger: true,
                        )
                      else
                        _SendButton(
                          icon: Icons.arrow_upward_rounded,
                          tooltip: tr(context, 'Send', 'Отправить'),
                          onTap: _canSend ? _send : null,
                          onLongPress: _pickMode,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            child: Row(
              children: [
                Text(
                  widget.busy
                      ? (_mode == 'queue'
                          ? tr(context, 'Enter queues after this turn', 'Enter — в очередь после хода')
                          : _mode == 'interrupt'
                              ? tr(context, 'Enter interrupts and sends', 'Enter — прервать и отправить')
                              : tr(context, 'Enter steers the running turn', 'Enter — направить текущий ход'))
                      : tr(context, 'Freehand can edit files and run commands on this phone',
                          'Freehand может менять файлы и запускать команды на телефоне'),
                  style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 10.5),
                ),
                const Spacer(),
                if (widget.busy)
                  Pressable(
                    onTap: _pickMode,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Text(
                        switch (_mode) {
                          'queue' => tr(context, 'Queue', 'В очередь'),
                          'interrupt' => tr(context, 'Interrupt', 'Прервать'),
                          _ => tr(context, 'Steer', 'Направить'),
                        },
                        style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionPanel extends StatelessWidget {
  const _SuggestionPanel({required this.items});
  final List<_PanelItem> items;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 6),
        children: items.map((item) {
          return InkWell(
            onTap: item.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Icon(item.icon, size: 15, color: p.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: context.text.bodySmall?.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
                        if (item.subtitle != null && item.subtitle!.isNotEmpty)
                          Text(item.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _PanelItem {
  _PanelItem({required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap, this.onLongPress, this.tooltip, this.filled = false});
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final child = Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? p.ink : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 19, color: filled ? p.bg : p.muted),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.icon, required this.onTap, this.onLongPress, this.tooltip, this.danger = false});
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final enabled = onTap != null;
    final child = AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: !enabled ? p.hairline : (danger ? p.ink : p.ink),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 20, color: !enabled ? p.faint : p.bg),
    );
    return Tooltip(
      message: tooltip ?? '',
      child: Pressable(onTap: onTap, onLongPress: onLongPress, child: child),
    );
  }
}
