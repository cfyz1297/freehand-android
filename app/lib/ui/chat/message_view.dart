import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../data/chat_timeline.dart';
import '../../data/models.dart';
import '../common/pressable.dart';
import 'markdown_view.dart';

String _toolTitle(BuildContext context, ToolEntry tool) {
  if (tool.name == 'request_user_input') {
    final questions = asList(tool.args['questions'])
        .map(asMap)
        .map((q) => strOf(q['title']))
        .where((title) => title.isNotEmpty)
        .toList();
    return questions.isNotEmpty ? questions.first : tr(context, 'Asked a question', 'Задал вопрос');
  }
  if (tool.description.isNotEmpty) return tool.description;
  if (tool.command.isNotEmpty) return tool.command.split('\n').first;
  return tool.name;
}

class UserMessage extends StatelessWidget {
  const UserMessage({super.key, required this.entry, this.onImage, this.onEdit, this.onQuote});
  final UserEntry entry;
  final void Function(String name)? onImage;
  final VoidCallback? onEdit;
  final VoidCallback? onQuote;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
        margin: const EdgeInsets.only(top: 18, bottom: 6),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(7),
          ),
          border: Border.all(color: p.hairline, width: 0.6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.pictures.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: entry.pictures.map((name) {
                    return GestureDetector(
                      onTap: () => onImage?.call(name),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Icon(Icons.image_rounded, size: 34, color: p.muted),
                      ),
                    );
                  }).toList(),
                ),
              ),
            SelectableText(
              entry.text,
              style: context.text.bodyLarge?.copyWith(fontSize: 15, height: 1.45, color: p.ink),
            ),
            if (onEdit != null || onQuote != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onQuote != null)
                      _SmallAction(icon: Icons.format_quote_rounded, label: tr(context, 'Quote', 'Цитата'), onTap: onQuote),
                    if (onEdit != null) const SizedBox(width: 4),
                    if (onEdit != null)
                      _SmallAction(icon: Icons.edit_outlined, label: tr(context, 'Edit', 'Изменить'), onTap: onEdit),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AssistantMessage extends StatelessWidget {
  const AssistantMessage({super.key, required this.entry, this.onCopy, this.onRegenerate, this.onQuote, this.onSpeak, this.onShare});
  final AssistantEntry entry;
  final VoidCallback? onCopy;
  final VoidCallback? onRegenerate;
  final VoidCallback? onQuote;
  final VoidCallback? onSpeak;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (entry.text.trim().isEmpty && !entry.streaming) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FreehandMarkdown(entry.text.trimLeft()),
          if (entry.streaming)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: _StreamingDot(),
            ),
          if (entry.cut)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.content_cut_rounded, size: 12, color: p.faint),
                  const SizedBox(width: 5),
                  Text(tr(context, 'Stopped', 'Остановлено'), style: context.text.labelSmall?.copyWith(color: p.faint)),
                ],
              ),
            ),
          if (!entry.streaming && entry.text.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _SmallAction(icon: Icons.copy_rounded, label: tr(context, 'Copy', 'Копировать'), onTap: onCopy),
                  if (onSpeak != null)
                    _SmallAction(icon: Icons.volume_up_outlined, label: tr(context, 'Read aloud', 'Озвучить'), onTap: onSpeak),
                  if (onQuote != null)
                    _SmallAction(icon: Icons.format_quote_rounded, label: tr(context, 'Quote', 'Цитата'), onTap: onQuote),
                  if (onRegenerate != null)
                    _SmallAction(icon: Icons.refresh_rounded, label: tr(context, 'Regenerate', 'Пересоздать'), onTap: onRegenerate),
                  if (onShare != null)
                    _SmallAction(icon: Icons.ios_share_rounded, label: tr(context, 'Share', 'Поделиться'), onTap: onShare),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StreamingDot extends StatefulWidget {
  const _StreamingDot();

  @override
  State<_StreamingDot> createState() => _StreamingDotState();
}

class _StreamingDotState extends State<_StreamingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: context.colors.accent.withOpacity(0.35 + 0.55 * _controller.value),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: p.faint),
            const SizedBox(width: 5),
            Text(label, style: context.text.labelSmall?.copyWith(color: p.faint)),
          ],
        ),
      ),
    );
  }
}

class ActivityBlock extends StatefulWidget {
  const ActivityBlock({super.key, required this.entries, this.live = false, this.onRetry});
  final List<ChatEntry> entries;
  final bool live;
  final VoidCallback? onRetry;

  @override
  State<ActivityBlock> createState() => _ActivityBlockState();
}

class _ActivityBlockState extends State<ActivityBlock> {
  bool _open = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ActivityBlock old) {
    super.didUpdateWidget(old);
    _syncTicker();
  }

  void _syncTicker() {
    final running = widget.live && widget.entries.whereType<ToolEntry>().any((t) => t.running);
    if (running && _ticker == null) {
      _startTicker();
    } else if (!running && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _startTicker() {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.live) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final tools = widget.entries.whereType<ToolEntry>().toList();
    final running = tools.any((t) => t.running);
    final failed = tools.any((t) => !t.running && !t.ok);
    final thoughts = widget.entries.whereType<ThoughtEntry>().length;
    final notes = widget.entries.whereType<NoteEntry>().toList();
    final failure = notes.where((n) => n.kind == 'turn_end' && n.data['status'] == 'error').lastOrNull;
    final summary = _summary(context, tools, thoughts, notes);
    final started = tools.where((t) => t.startedAt != null).map((t) => t.startedAt!).fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    final seconds = started == null ? 0 : DateTime.now().difference(started).inSeconds;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: p.surface.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.hairline, width: 0.6),
              ),
              child: Row(
                children: [
                  if (running)
                    SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.8, color: p.accent))
                  else
                    Icon(failed ? Icons.error_outline_rounded : Icons.auto_awesome_rounded,
                        size: 14, color: failed ? p.danger : p.faint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium?.copyWith(color: p.muted, fontSize: 12.5),
                    ),
                  ),
                  if (running)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text('${seconds}s', style: context.text.labelSmall?.copyWith(color: p.faint)),
                    ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: AppMotion.of(context, AppMotion.fast),
                    child: Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: p.faint),
                  ),
                ],
              ),
            ),
          ),
          if (failure != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 14, color: p.danger),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr(context, 'Error: ${failure.data['summary'] ?? 'the turn did not finish'}',
                          'Ошибка: ${failure.data['summary'] ?? 'ход не завершён'}'),
                      style: context.text.labelMedium?.copyWith(color: p.danger, fontSize: 12, height: 1.4),
                    ),
                  ),
                  if (widget.onRetry != null)
                    TextButton(
                      onPressed: widget.onRetry,
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(tr(context, 'Try again', 'Повторить'),
                          style: context.text.labelSmall?.copyWith(color: p.accent, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.entries.map((entry) => _entryView(entry)).toList(),
              ),
            ),
            crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: AppMotion.of(context, AppMotion.base),
            sizeCurve: AppMotion.enter,
          ),
        ],
      ),
    );
  }

  String _summary(BuildContext context, List<ToolEntry> tools, int thoughts, List<NoteEntry> notes) {
    if (tools.isEmpty && notes.isEmpty) {
      return thoughts > 1
          ? tr(context, 'Thinking · $thoughts notes', 'Размышления · $thoughts')
          : tr(context, 'Thinking', 'Размышления');
    }
    if (tools.length == 1 && tools.first.name == 'request_user_input') {
      return _toolTitle(context, tools.first);
    }
    if (tools.length == 1 && tools.first.description.isNotEmpty) {
      return tools.first.description;
    }
    if (tools.length == 1 && tools.first.command.isNotEmpty) {
      return tools.first.command.split('\n').first;
    }
    final commands = tools.where((t) => t.name == 'bash').length;
    final edits = notes.where((n) => n.kind == 'edit').length;
    final parts = <String>[];
    if (commands > 0) parts.add(tr(context, '$commands ${commands == 1 ? 'command' : 'commands'}', '$commands команд'));
    if (tools.length - commands > 0) parts.add(tr(context, '${tools.length - commands} tools', '${tools.length - commands} инструм.'));
    if (edits > 0) parts.add(tr(context, '$edits context ${edits == 1 ? 'edit' : 'edits'}', 'правок контекста: $edits'));
    if (thoughts > 0) parts.add(tr(context, 'reasoning', 'размышления'));
    return parts.isEmpty ? tr(context, 'Worked', 'Выполнено') : parts.join(' · ');
  }

  Widget _entryView(ChatEntry entry) {
    if (entry is NoteEntry && entry.kind == 'turn_end' && entry.data['status'] == 'error') {
      return const SizedBox.shrink();
    }
    if (entry is ToolEntry) return ToolCard(entry: entry);
    if (entry is ThoughtEntry) return ThoughtCard(entry: entry);
    if (entry is NoteEntry) return NoteRow(entry: entry);
    if (entry is ShellEntry) return ShellCard(entry: entry);
    return const SizedBox.shrink();
  }
}

class ToolCard extends StatefulWidget {
  const ToolCard({super.key, required this.entry});
  final ToolEntry entry;

  @override
  State<ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<ToolCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final tool = widget.entry;
    final title = _toolTitle(context, tool);
    final output = stripAnsi(tool.output).trim();
    final hasOutput = output.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tool.running ? p.accent.withOpacity(0.25) : p.hairline, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: hasOutput ? () => setState(() => _open = !_open) : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(8)),
                    child: Icon(
                      tool.name == 'bash'
                          ? Icons.terminal_rounded
                          : tool.name == 'request_user_input'
                              ? Icons.help_outline_rounded
                              : Icons.build_circle_outlined,
                      size: 14,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.ink, fontWeight: FontWeight.w600, fontFamily: tool.command.isNotEmpty ? 'JetBrainsMono' : null, fontSize: tool.command.isNotEmpty ? 11.5 : 12.5, height: 1.4)),
                        if (tool.command.isNotEmpty && tool.description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text('\$ ${tool.command.split('\n').first}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: p.faint)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (tool.running)
                    SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: p.accent))
                  else
                    Icon(tool.ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                        size: 15, color: tool.ok ? p.success : p.danger),
                  if (hasOutput) ...[
                    const SizedBox(width: 4),
                    Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: p.faint),
                  ],
                ],
              ),
            ),
          ),
          if (_open && hasOutput)
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(10)),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Pressable(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: output));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Copied', 'Скопировано'))));
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.copy_rounded, size: 12, color: p.faint),
                              const SizedBox(width: 4),
                              Text(tr(context, 'Copy', 'Копировать'), style: context.text.labelSmall?.copyWith(color: p.faint)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SelectableText(
                      output,
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, height: 1.5, color: tool.ok ? p.ink : p.danger),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ThoughtCard extends StatefulWidget {
  const ThoughtCard({super.key, required this.entry});
  final ThoughtEntry entry;

  @override
  State<ThoughtCard> createState() => _ThoughtCardState();
}

class _ThoughtCardState extends State<ThoughtCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: p.surfaceAlt.withOpacity(0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 14, color: p.violet),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.entry.streaming ? tr(context, 'Thinking…', 'Размышления…') : tr(context, 'Thoughts', 'Размышления'),
                      style: context.text.labelMedium?.copyWith(color: p.muted, fontSize: 12),
                    ),
                  ),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: p.faint),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: SelectableText(
                widget.entry.text.trim(),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.55, fontStyle: FontStyle.italic),
              ),
            ),
        ],
      ),
    );
  }
}

class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.entry});
  final NoteEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final unfinished = tr(context, 'the turn did not finish', 'ход не завершён');
    final (icon, text, color) = switch (entry.kind) {
      'compaction' => (Icons.compress_rounded, entry.text.isEmpty ? tr(context, 'Context compacted', 'Контекст сжат') : entry.text, p.muted),
      'edit' => (Icons.edit_note_rounded, entry.text.isEmpty ? tr(context, 'Edited its context', 'Контекст изменён') : entry.text, p.violet),
      'interrupt' => (Icons.stop_circle_outlined, tr(context, 'Stopped', 'Остановлено'), p.warning),
      'finish' => (Icons.check_circle_outline_rounded, entry.text.isEmpty ? tr(context, 'Finished', 'Готово') : entry.text, p.success),
      'refusal' => (Icons.shield_outlined, tr(context, 'The model declined this request', 'Модель отклонила запрос'), p.warning),
      'error' => (Icons.error_outline_rounded, entry.text.isEmpty ? tr(context, 'Something went wrong', 'Что-то пошло не так') : entry.text, p.danger),
      'retry' => (Icons.refresh_rounded, entry.text.isEmpty ? tr(context, 'Retrying', 'Повтор…') : entry.text, p.warning),
      'turn_end' => (Icons.check_rounded, tr(context, 'Turn finished', 'Ход завершён'), p.faint),
      _ => (Icons.info_outline_rounded, entry.text, p.faint),
    };
    if (entry.kind == 'turn_end' && entry.data['status'] != 'error') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 13, color: color)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              entry.kind == 'turn_end' && entry.data['status'] == 'error'
                  ? tr(context, 'Error: ${entry.data['summary'] ?? unfinished}', 'Ошибка: ${entry.data['summary'] ?? unfinished}')
                  : text,
              style: context.text.labelMedium?.copyWith(color: color, fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class ShellCard extends StatelessWidget {
  const ShellCard({super.key, required this.entry});
  final ShellEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: p.codeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.terminal_rounded, size: 13, color: p.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('\$ ${entry.command}', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink, fontWeight: FontWeight.w600)),
              ),
              Text(tr(context, 'exit ${entry.rc}', 'код ${entry.rc}'), style: context.text.labelSmall?.copyWith(color: entry.rc == 0 ? p.faint : p.danger)),
              if (entry.output.trim().isNotEmpty)
                Pressable(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: stripAnsi(entry.output).trim()));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Copied', 'Скопировано'))));
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.copy_rounded, size: 13, color: p.faint),
                  ),
                ),
            ],
          ),
          if (entry.output.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: SelectableText(stripAnsi(entry.output).trim(), style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.5, color: p.muted)),
            ),
        ],
      ),
    );
  }
}

String stripAnsi(String text) => text.replaceAll(RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]'), '');
