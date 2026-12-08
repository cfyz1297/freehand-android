import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../common/brand.dart';
import '../common/pressable.dart';

class WelcomeView extends StatelessWidget {
  const WelcomeView({
    super.key,
    required this.projectName,
    required this.onSuggestion,
    required this.onProjectTap,
    required this.onSignIn,
    required this.signedIn,
    required this.ready,
  });

  final String projectName;
  final ValueChanged<String> onSuggestion;
  final VoidCallback onProjectTap;
  final VoidCallback onSignIn;
  final bool signedIn;
  final bool ready;

  static List<(IconData, String, String)> suggestionsFor(BuildContext context) => [
        (Icons.explore_outlined, tr(context, 'Explain this project', 'Объясни проект'),
            tr(context, 'What is this codebase, and where do I start?', 'Что это за проект и с чего начать?')),
        (Icons.bug_report_outlined, tr(context, 'Fix a failing test', 'Почини падающий тест'),
            tr(context, 'Find the failing test, fix it and run the suite.', 'Найди падающий тест, почини и запусти все тесты.')),
        (Icons.auto_awesome_outlined, tr(context, 'Build a feature', 'Сделай функцию'),
            tr(context, 'Add a small feature with tests.', 'Добавь небольшую функцию с тестами.')),
        (Icons.difference_outlined, tr(context, 'Review my changes', 'Проверь изменения'),
            tr(context, 'Review the uncommitted changes and point out risks.', 'Проверь незакоммиченные изменения и укажи риски.')),
      ];

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final wide = MediaQuery.sizeOf(context).width > 620;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrushMark(size: 54),
              const SizedBox(height: 18),
              Text(
                'Freehand',
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontSize: wide ? 50 : 42,
                  height: 1,
                  letterSpacing: -1.2,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                  fontVariations: const [FontVariation('wght', 600), FontVariation('opsz', 48)],
                ),
              ),
              const SizedBox(height: 9),
              ShaderMask(
                shaderCallback: (bounds) => p.brush.createShader(bounds),
                blendMode: BlendMode.srcIn,
                child: Text(
                  'Give the model a freehand!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                    fontStyle: FontStyle.italic,
                    fontSize: wide ? 24 : 21,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    fontVariations: const [FontVariation('wght', 520), FontVariation('opsz', 28)],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Pressable(
                onTap: onProjectTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.surface.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.folder_outlined, size: 13, color: p.muted),
                      const SizedBox(width: 6),
                      Text(tr(context, 'Work in ', 'Проект: '), style: context.text.labelMedium?.copyWith(color: p.muted, fontSize: 12)),
                      Flexible(
                        child: Text(
                          projectName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: p.muted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),
              if (!signedIn)
                _SignInCard(
                  onTap: onSignIn,
                  title: tr(context, 'Add a model to begin', 'Добавь модель'),
                  message: tr(context,
                      'Use OpenAI, Anthropic, OpenRouter or another OpenAI-compatible service. Keys stay on this phone.',
                      'OpenAI, Anthropic, OpenRouter или другой OpenAI-совместимый сервис. Ключи остаются на телефоне.'),
                )
              else if (!ready)
                _SignInCard(
                  onTap: onSignIn,
                  title: tr(context, 'Finish signing in', 'Заверши вход'),
                  message: tr(context, 'Freehand needs a model credential before the first turn.',
                      'Для первого запроса нужен ключ модели.'),
                ),
              if (!signedIn || !ready) const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: wide ? 2 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: wide ? 2.85 : 2.15,
                children: suggestionsFor(context).map((item) {
                  return Pressable(
                    onTap: () => onSuggestion(item.$3),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(13, 11, 11, 11),
                      decoration: BoxDecoration(
                        color: p.surface.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: p.hairline, width: 0.7),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.$1, size: 16, color: p.accent),
                          const SizedBox(height: 7),
                          Text(item.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.ink, fontWeight: FontWeight.w600, height: 1.3)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Text(
                tr(context,
                  'Freehand runs in a private Ubuntu environment on this phone.\nIt can read and change files in the project above.',
                  'Freehand работает в приватном Ubuntu на этом телефоне.\nОн может читать и менять файлы проекта выше.'),
                textAlign: TextAlign.center,
                style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.6, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard({required this.onTap, this.title = 'Add a model to begin', this.message = 'Use OpenAI, Anthropic, OpenRouter or another OpenAI-compatible service. Keys stay on this phone.'});
  final VoidCallback onTap;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [p.accentSoft, p.surface], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.accent.withOpacity(0.2), width: 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(11)),
              child: const Icon(Icons.key_rounded, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(message, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, size: 17, color: p.accent),
          ],
        ),
      ),
    );
  }
}
