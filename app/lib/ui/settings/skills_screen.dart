import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/i18n.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/controlled_dialog.dart';
import '../common/empty_view.dart';

class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  List<Map<String, dynamic>> _skills = const [];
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
      final data = await api.workbenchGet('skills');
      if (!mounted) return;
      setState(() => _skills = asList(data['items']).map(asMap).toList());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit({Map<String, dynamic>? skill}) async {
    final p = context.colors;
    final app = context.read<AppState>();
    final api = app.api;
    if (api == null) return;
    final name = TextEditingController(text: strOf(skill?['name']));
    final text = TextEditingController(text: strOf(skill?['text']));
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ControlledDialog(
        controllers: [name, text],
        child: AlertDialog(
          backgroundColor: p.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(skill == null ? tr(context, 'New skill', 'Новый skill') : tr(context, 'Edit skill', 'Изменить skill'),
              style: context.text.headlineSmall),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    readOnly: skill != null,
                    decoration: InputDecoration(labelText: tr(context, 'Name', 'Название'), hintText: 'release-checklist'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: text,
                    minLines: 8,
                    maxLines: 14,
                    style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                    decoration: InputDecoration(
                      labelText: 'SKILL.md',
                      alignLabelWithHint: true,
                      hintText: tr(context, '---\ndescription: ...\n---\n\nInstructions for the model.',
                          '---\ndescription: ...\n---\n\nИнструкции для модели.'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
              child: Text(tr(context, 'Save', 'Сохранить')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty || text.text.trim().isEmpty) {
      return;
    }
    try {
      await api.workbenchAction('skill', {
        'name': name.text.trim(),
        'text': text.text,
        'replace': skill != null,
      });
      await app.refresh();
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _remove(Map<String, dynamic> skill) async {
    final p = context.colors;
    final app = context.read<AppState>();
    final name = strOf(skill['name']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr(context, 'Remove $name?', 'Удалить $name?'), style: context.text.headlineSmall),
        content: Text(tr(context, 'The SKILL.md is deleted from ~/.freehand/skills.', 'SKILL.md будет удалён из ~/.freehand/skills.'),
            style: context.text.bodySmall?.copyWith(color: p.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
            child: Text(tr(context, 'Remove', 'Удалить')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!context.mounted) return;
    try {
      await app.api?.workbenchAction('skill', {'name': name, 'remove': true, 'confirm': true});
      await app.refresh();
      if (!mounted) return;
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
        title: const Text('Skills'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [
          IconButton(onPressed: () => _edit(), icon: const Icon(Icons.add_rounded), tooltip: tr(context, 'New skill', 'Новый skill')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
              ? EmptyView(icon: Icons.extension_outlined, title: tr(context, 'Could not load skills', 'Не удалось загрузить skills'), message: _error)
              : _skills.isEmpty
                  ? EmptyView(
                      icon: Icons.extension_outlined,
                      title: tr(context, 'No skills yet', 'Skills пока нет'),
                      message: tr(context, 'A skill is a folder with a SKILL.md. Add one here or put it in ~/.freehand/skills.',
                          'Skill — это папка с файлом SKILL.md. Добавь его здесь или положи в ~/.freehand/skills.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                      itemCount: _skills.length,
                      separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                      itemBuilder: (context, index) {
                        final skill = _skills[index];
                        final name = strOf(skill['name']);
                        final text = strOf(skill['text']);
                        final description = _description(text);
                        return InkWell(
                          onTap: () => _edit(skill: skill),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(9)),
                                  child: Icon(Icons.extension_outlined, size: 15, color: p.muted),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(name, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                      if (description.isNotEmpty)
                                        Text(description, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
                                      Text(strOf(skill['path']), style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _remove(skill),
                                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }

  String _description(String text) {
    final match = RegExp(r'^---\s*\n(.*?)\n---', dotAll: true).firstMatch(text);
    if (match != null) {
      for (final line in match.group(1)!.split('\n')) {
        if (line.toLowerCase().startsWith('description:')) {
          return line.substring(line.indexOf(':') + 1).trim().replaceAll(RegExp(r'''^["']|["']$'''), '');
        }
      }
    }
    for (final line in text.split('\n')) {
      final clean = line.replaceAll('#', '').trim();
      if (clean.isNotEmpty && !clean.startsWith('---')) return clean;
    }
    return '';
  }
}
