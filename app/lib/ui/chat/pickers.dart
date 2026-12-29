import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../common/controlled_dialog.dart';
import '../common/pressable.dart';

Future<(String, String)?> showModelPicker(
  BuildContext context, {
  required String current,
  required String effort,
  required List<String> efforts,
  required ModelsReply? reply,
}) {
  return showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final p = context.colors;
      var selected = current;
      var selectedEffort = effort;
      final models = reply?.models ?? const <ModelInfo>[];
      final allEfforts = efforts.isEmpty ? (reply?.efforts[selected] ?? const <String>[]) : efforts;
      return StatefulBuilder(builder: (context, setState) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 20),
                Text(tr(context, 'Model', 'Модель'), style: context.text.headlineMedium),
                const SizedBox(height: 4),
                Text(tr(context, 'The strongest model you have access to gets the most out of Freehand.',
                        'Самая сильная доступная модель раскроет Freehand лучше всего.'),
                    style: context.text.bodySmall?.copyWith(color: p.muted)),
                const SizedBox(height: 14),
                if (models.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                        tr(context, 'No model list yet. Add a key first; the current model is "$selected".',
                            'Списка моделей пока нет. Сначала добавь ключ; текущая модель — "$selected".'),
                        style: context.text.bodySmall?.copyWith(color: p.muted)),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: models.length,
                      itemBuilder: (context, index) {
                        final m = models[index];
                        final active = m.id == selected;
                        return Pressable(
                          onTap: () => setState(() {
                            selected = m.id;
                            final next = reply?.efforts[m.id] ?? const <String>[];
                            if (next.isNotEmpty && !next.contains(selectedEffort)) selectedEffort = next.contains('high') ? 'high' : next.first;
                          }),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                            decoration: BoxDecoration(
                              color: active ? p.surfaceAlt : Colors.transparent,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: active ? p.accent.withOpacity(0.3) : p.hairline, width: 0.7),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                      if (m.description.isNotEmpty)
                                        Text(m.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.faint)),
                                    ],
                                  ),
                                ),
                                if (active) Icon(Icons.check_rounded, size: 17, color: p.accent),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                if (allEfforts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(tr(context, 'Reasoning effort', 'Глубина рассуждений'), style: context.text.labelMedium?.copyWith(color: p.muted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: allEfforts.map((e) {
                      final active = e == selectedEffort;
                      return Pressable(
                        onTap: () => setState(() => selectedEffort = e),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? p.ink : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(e, style: context.text.labelSmall?.copyWith(color: active ? p.bg : p.muted, fontWeight: FontWeight.w700)),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.pop(context, (selected, selectedEffort)),
                  style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
                  child: Text(tr(context, 'Use this model', 'Использовать эту модель')),
                ),
              ],
            ),
          ),
        );
      });
    },
  );
}

Future<(String?, bool)?> showProjectPicker(BuildContext context, Overview? overview, {String? currentPath}) {
  return showModalBottomSheet<(String?, bool)>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final p = context.colors;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 20),
              Text(tr(context, 'Work in', 'Работать в'), style: context.text.headlineMedium),
              const SizedBox(height: 4),
              Text(tr(context, 'A project is a folder the agent can read and change.',
                      'Проект — это папка, которую агент может читать и изменять.'),
                  style: context.text.bodySmall?.copyWith(color: p.muted)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _projectRow(context,
                        icon: Icons.inbox_outlined,
                        title: tr(context, 'No project', 'Без проекта'),
                        subtitle: tr(context, 'A private workspace for one conversation', 'Личное рабочее пространство для одного разговора'),
                        active: currentPath == null,
                        onTap: () => Navigator.pop(context, (null, true))),
                    ...?overview?.projects.map((project) => _projectRow(
                          context,
                          icon: Icons.folder_outlined,
                          title: project.name,
                          subtitle: project.path ?? '',
                          active: currentPath == project.path,
                          onTap: () => Navigator.pop(context, (project.path, false)),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final path = await _askFolder(context, initial: overview?.cwd ?? '/root/workspace');
                  if (path != null && context.mounted) Navigator.pop(context, (path, false));
                },
                icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                label: Text(tr(context, 'Add a folder', 'Добавить папку')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<String?> _askFolder(BuildContext context, {required String initial}) async {
  final controller = TextEditingController(text: initial);
  final p = context.colors;
  final result = await showDialog<String>(
    context: context,
    builder: (context) => ControlledDialog(
      controllers: [controller],
      child: AlertDialog(
      backgroundColor: p.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(tr(context, 'Folder inside the phone', 'Папка на телефоне'), style: context.text.headlineSmall),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, 'The path must exist inside Freehand\'s Linux environment.',
                  'Путь должен существовать в Linux-окружении Freehand.'),
              style: context.text.bodySmall?.copyWith(color: p.muted)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: p.surfaceAlt,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
          child: Text(tr(context, 'Use folder', 'Использовать папку')),
        ),
      ],
      ),
    ),
  );
  return result;
}

Widget _projectRow(BuildContext context, {required IconData icon, required String title, required String subtitle, required bool active, required VoidCallback onTap}) {
  final p = context.colors;
  return Pressable(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: active ? p.surfaceAlt : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: active ? p.accent.withOpacity(0.3) : p.hairline, width: 0.7),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: active ? p.accent : p.muted),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitle.isNotEmpty)
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.faint)),
              ],
            ),
          ),
          if (active) Icon(Icons.check_rounded, size: 17, color: p.accent),
        ],
      ),
    ),
  );
}
