import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../common/brand.dart';
import '../common/connect_server_sheet.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ambient =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat();

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = context.colors;
    final installing = state.runtime.busy || state.runtime.phase == 'starting';
    final progress = state.runtime.progress.clamp(0.0, 1.0);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: p.bg),
          AnimatedBuilder(
            animation: _ambient,
            builder: (context, _) => CustomPaint(painter: _AmbientPainter(_ambient.value, p)),
          ),
          SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth > 680;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(wide ? 56 : 26, 22, wide ? 56 : 26, 26),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 70),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: BrandLockup(markSize: 25, fontSize: 25)),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                              border: Border.all(color: p.hairline),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.smartphone_rounded, size: 13, color: p.muted),
                                const SizedBox(width: 6),
                                Text(tr(context, 'on-device', 'на телефоне'), style: context.text.labelSmall?.copyWith(color: p.muted, letterSpacing: 0.2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: wide ? 90 : constraints.maxHeight * 0.07),
                      Center(
                        child: Column(
                          children: [
                            const AnimatedBrushMark(size: 80),
                            const SizedBox(height: 22),
                            Text(
                              tr(context, 'Give the model\na freehand.', 'Дай модели\nсвободу.'),
                              textAlign: TextAlign.center,
                              style: context.text.displayLarge?.copyWith(fontSize: wide ? 60 : 41, height: 0.98, letterSpacing: -1.2),
                            ),
                            const SizedBox(height: 18),
                            ShaderMask(
                              shaderCallback: (bounds) => p.brush.createShader(bounds),
                              blendMode: BlendMode.srcIn,
                              child: Text(
                                tr(context, 'A coding agent that runs on your phone.', 'Кодовый агент прямо на телефоне.'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Fraunces',
                                  fontStyle: FontStyle.italic,
                                  fontSize: wide ? 23 : 18.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                  fontVariations: const [FontVariation('wght', 520), FontVariation('opsz', 28)],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: Text(
                                tr(context,
                                  'The real Freehand, with Ubuntu, Python, bash and git in a private Linux environment. '
                                  'No PC, no root, no Termux. Your conversations and keys stay on this phone.',
                                  'Настоящий Freehand: Ubuntu, Python, bash и git в приватной Linux-среде. '
                                  'Без ПК, root и Termux. Разговоры и ключи остаются на телефоне.'),
                                textAlign: TextAlign.center,
                                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.6),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _Pill(icon: Icons.terminal_rounded, label: tr(context, 'bash + git', 'bash + git')),
                                _Pill(icon: Icons.memory_rounded, label: 'Python 3.12'),
                                _Pill(icon: Icons.lock_outline_rounded, label: tr(context, 'private on-device', 'приватно на телефоне')),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            children: [
                              AnimatedSwitcher(
                                duration: AppMotion.of(context, AppMotion.base),
                                child: installing
                                    ? _InstallCard(
                                        key: const ValueKey('progress'),
                                        progress: progress,
                                        message: state.runtime.message.isEmpty ? tr(context, 'Preparing the environment', 'Готовлю окружение') : state.runtime.message,
                                      )
                                    : FilledButton(
                                        key: const ValueKey('button'),
                                        onPressed: () => _start(context),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: p.ink,
                                          foregroundColor: p.bg,
                                          minimumSize: const Size.fromHeight(56),
                                          shape: const StadiumBorder(),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(tr(context, 'Set up Freehand', 'Настроить Freehand'), style: context.text.titleMedium?.copyWith(color: p.bg, fontWeight: FontWeight.w700)),
                                            const SizedBox(width: 10),
                                            Icon(Icons.arrow_forward_rounded, size: 19, color: p.bg),
                                          ],
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                installing
                                    ? tr(context, 'First launch unpacks about 1 GB once. Keep the app open.',
                                        'Первый запуск распаковывает около 1 ГБ. Не закрывай приложение.')
                                    : tr(context, 'One-time setup. Everything then works offline until the model is called.',
                                        'Однократная настройка. Дальше всё работает офлайн, пока не вызывается модель.'),
                                textAlign: TextAlign.center,
                                style: context.text.bodySmall?.copyWith(color: p.faint, height: 1.5),
                              ),
                              const SizedBox(height: 16),
                              TextButton(
                                onPressed: () async {
                                  final log = await state.engineLogs();
                                  if (!context.mounted) return;
                                  showDialog<void>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text(tr(context, 'Engine log', 'Лог движка')),
                                      content: SizedBox(
                                        width: 640,
                                        height: 420,
                                        child: SingleChildScrollView(
                                          child: SelectableText(log.isEmpty ? tr(context, 'The engine has not written a log yet.', 'Движок ещё не написал лог.') : log,
                                              style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.4)),
                                        ),
                                      ),
                                      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Close', 'Закрыть')))],
                                    ),
                                  );
                                },
                                style: TextButton.styleFrom(foregroundColor: p.muted),
                                child: Text(tr(context, 'Show engine log', 'Показать лог движка')),
                              ),
                              TextButton(
                                onPressed: () => showConnectServerSheet(context),
                                style: TextButton.styleFrom(foregroundColor: p.muted),
                                child: Text(tr(context, 'Use a Freehand server instead', 'Подключиться к серверу Freehand')),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _start(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final state = context.read<AppState>();
    await state.installAndStart();
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface.withOpacity(0.7),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: p.muted),
          const SizedBox(width: 6),
          Text(label, style: context.text.labelSmall?.copyWith(color: p.muted)),
        ],
      ),
    );
  }
}

class _InstallCard extends StatelessWidget {
  const _InstallCard({super.key, required this.progress, required this.message});
  final double progress;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
              Text('${(progress * 100).round()}%', style: context.text.labelMedium?.copyWith(color: p.accent)),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress <= 0 ? null : progress,
              minHeight: 4,
              backgroundColor: p.hairline,
              color: p.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter(this.t, this.palette);
  final double t;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [palette.accent.withOpacity(0.10), palette.violet.withOpacity(0.08), palette.blue.withOpacity(0.05)];
    for (var i = 0; i < 3; i++) {
      final angle = t * math.pi * 2 + i * 2.1;
      final center = Offset(
        size.width * (0.5 + 0.34 * math.cos(angle + i)),
        size.height * (0.36 + 0.20 * math.sin(angle * 0.7 + i)),
      );
      final radius = size.shortestSide * (0.34 + i * 0.05);
      final paint = Paint()
        ..shader = RadialGradient(colors: [colors[i], colors[i].withOpacity(0)]).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.t != t || old.palette != palette;
}
