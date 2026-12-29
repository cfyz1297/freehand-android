import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/chat_controller.dart';
import '../common/pressable.dart';

class QuestionBanner extends StatelessWidget {
  const QuestionBanner({
    super.key,
    required this.requests,
    required this.onPick,
  });

  final List<QuestionRequest> requests;
  final ValueChanged<QuestionRequest> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Column(
        children: [
          for (var i = 0; i < requests.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == requests.length - 1 ? 0 : 6,
              ),
              child: Pressable(
                onTap: () => onPick(requests[i]),
                borderRadius: BorderRadius.circular(14),
                semanticLabel: requests[i].questions.first.title,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: p.accent.withOpacity(0.4),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: p.accentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.help_outline_rounded,
                          size: 16,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              requests[i].wait
                                  ? tr(
                                      context,
                                      'The model is waiting for your answer',
                                      'Модель ждёт твоего ответа',
                                    )
                                  : tr(
                                      context,
                                      'The model asked a question',
                                      'Модель задала вопрос',
                                    ),
                              style: context.text.labelSmall?.copyWith(
                                color: p.accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              requests[i].questions.first.title +
                                  (requests[i].questions.length > 1
                                      ? '  +${requests[i].questions.length - 1}'
                                      : ''),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(
                                color: p.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tr(context, 'Answer', 'Ответить'),
                        style: context.text.labelSmall?.copyWith(
                          color: p.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showQuestionSheet(
  BuildContext context,
  ChatController chat,
  QuestionRequest request,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.colors.bg,
    builder: (_) => QuestionSheet(
      request: request,
      onAnswer: (answers) => chat.answerQuestion(request.id, answers),
      onDraft: (drafted) => chat.markQuestionDraft(request.id, drafted),
    ),
  );
}

class QuestionSheet extends StatefulWidget {
  const QuestionSheet({
    super.key,
    required this.request,
    required this.onAnswer,
    this.onDraft,
  });

  final QuestionRequest request;
  final Future<void> Function(List<String>? answers) onAnswer;
  final ValueChanged<bool>? onDraft;

  @override
  State<QuestionSheet> createState() => _QuestionSheetState();
}

class _QuestionSheetState extends State<QuestionSheet> {
  late final List<TextEditingController> _controllers;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _controllers = [
      for (final _ in widget.request.questions) TextEditingController(),
    ];
  }

  @override
  void dispose() {
    widget.onDraft?.call(false);
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _ready => _controllers.every((c) => c.text.trim().isNotEmpty);
  bool get _drafted => _controllers.any((c) => c.text.trim().isNotEmpty);

  void _changed() {
    setState(() {});
    widget.onDraft?.call(_drafted);
  }

  Future<void> _submit(List<String>? answers) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await widget.onAnswer(answers);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final request = widget.request;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        2,
        18,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              request.wait
                  ? tr(
                      context,
                      'The model is waiting for your answer',
                      'Модель ждёт твоего ответа',
                    )
                  : tr(
                      context,
                      'Questions from the model',
                      'Вопросы от модели',
                    ),
              style: context.text.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                context,
                'Pick an option or type your own answer.',
                'Выбери вариант или напиши свой ответ.',
              ),
              style: context.text.labelSmall?.copyWith(color: p.faint),
            ),
            for (var i = 0; i < request.questions.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      request.questions.length > 1
                          ? '${i + 1}. ${request.questions[i].title}'
                          : request.questions[i].title,
                      style: context.text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (request.questions[i].options.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final option in request.questions[i].options)
                              ChoiceChip(
                                label: Text(option),
                                selected: _controllers[i].text == option,
                                showCheckmark: false,
                                onSelected: _sending
                                    ? null
                                    : (selected) {
                                        _controllers[i].text = selected
                                            ? option
                                            : '';
                                        _controllers[i].selection =
                                            TextSelection.collapsed(
                                              offset:
                                                  _controllers[i].text.length,
                                            );
                                        _changed();
                                      },
                                selectedColor: p.accentSoft,
                                backgroundColor: p.surfaceAlt,
                                side: BorderSide(color: p.hairline, width: 0.7),
                                labelStyle: context.text.labelMedium?.copyWith(
                                  color: p.ink,
                                ),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: TextField(
                        controller: _controllers[i],
                        enabled: !_sending,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: request.questions[i].options.isEmpty
                              ? tr(context, 'Type your answer…', 'Введи ответ…')
                              : tr(context, 'Something else…', 'Другой ответ…'),
                          filled: true,
                          fillColor: p.surfaceAlt,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: p.hairline,
                              width: 0.7,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: p.hairline,
                              width: 0.7,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: p.accent, width: 1),
                          ),
                        ),
                        onChanged: (_) => _changed(),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: _sending ? null : () => _submit(null),
                  child: Text(tr(context, 'Skip', 'Пропустить')),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _sending || !_ready
                      ? null
                      : () => _submit([
                          for (final c in _controllers) c.text.trim(),
                        ]),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.bg,
                  ),
                  child: _sending
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.7,
                            color: p.bg,
                          ),
                        )
                      : Text(tr(context, 'Send answer', 'Отправить ответ')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
