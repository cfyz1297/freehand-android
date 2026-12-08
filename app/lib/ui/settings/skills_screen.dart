import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';

class SkillsScreen extends StatelessWidget {
  const SkillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = context.colors;
    final skills = app.settings?.skills ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skills'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
      ),
      body: skills.isEmpty
          ? const EmptyView(
              icon: Icons.extension_outlined,
              title: 'No skills yet',
              message: 'A skill is a folder with a SKILL.md. Freehand finds them in ~/.freehand/skills and in the project.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              itemCount: skills.length,
              separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
              itemBuilder: (context, index) {
                final skill = skills[index] is Map ? Map<String, dynamic>.from(skills[index] as Map) : <String, dynamic>{};
                return Padding(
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
                            Text('${skill['name'] ?? 'Skill'}', style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                            Text('${skill['description'] ?? ''}', style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
                            if ('${skill['path'] ?? ''}'.isNotEmpty)
                              Text('${skill['path']}', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
