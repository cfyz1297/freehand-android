import 'dart:math' as math;
import 'dart:ui' show FontVariation;

import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// The brush stroke of Freehand, drawn rather than shipped: three tapered ribbons in one gradient.
class BrushMark extends StatelessWidget {
  const BrushMark({super.key, this.size = 28, this.progress = 1, this.muted = false});

  final double size;
  final double progress;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _BrushPainter(
          progress: progress.clamp(0, 1),
          gradient: muted ? null : colors.brush,
          fallback: muted ? colors.muted : colors.accent,
        ),
      ),
    );
  }
}

class _BrushPainter extends CustomPainter {
  _BrushPainter({required this.progress, required this.gradient, required this.fallback});
  final double progress;
  final Gradient? gradient;
  final Color fallback;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final s = size.shortestSide;
    final ribbon = Path()
      ..moveTo(s * 0.33, s * 0.86)
      ..cubicTo(s * 0.38, s * 0.64, s * 0.55, s * 0.52, s * 0.54, s * 0.35)
      ..cubicTo(s * 0.53, s * 0.20, s * 0.43, s * 0.15, s * 0.42, s * 0.25)
      ..cubicTo(s * 0.41, s * 0.38, s * 0.55, s * 0.55, s * 0.63, s * 0.72);
    final cross = Path()
      ..moveTo(s * 0.22, s * 0.58)
      ..cubicTo(s * 0.38, s * 0.52, s * 0.55, s * 0.48, s * 0.78, s * 0.50);
    final tail = Path()
      ..moveTo(s * 0.33, s * 0.86)
      ..cubicTo(s * 0.40, s * 0.90, s * 0.47, s * 0.90, s * 0.55, s * 0.86);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = gradient?.createShader(Offset.zero & size)
      ..color = gradient == null ? fallback : Colors.white;

    final parts = [ribbon, cross, tail];
    final widths = [s * 0.135, s * 0.105, s * 0.085];
    final shares = [0.56, 0.28, 0.16];
    var consumed = 0.0;
    for (var i = 0; i < parts.length; i++) {
      final share = shares[i];
      final local = ((progress - consumed) / share).clamp(0.0, 1.0);
      consumed += share;
      if (local <= 0) continue;
      final metric = parts[i].computeMetrics().first;
      final drawn = metric.extractPath(0, metric.length * local);
      paint.strokeWidth = widths[i];
      canvas.drawPath(drawn, paint);
    }
  }

  @override
  bool shouldRepaint(_BrushPainter old) =>
      old.progress != progress || old.gradient != gradient || old.fallback != fallback;
}

/// Big animated mark for the welcome screen: the ribbon draws itself in, then breathes.
class AnimatedBrushMark extends StatefulWidget {
  const AnimatedBrushMark({super.key, this.size = 64});
  final double size;

  @override
  State<AnimatedBrushMark> createState() => _AnimatedBrushMarkState();
}

class _AnimatedBrushMarkState extends State<AnimatedBrushMark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: AppMotion.splash);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AppMotion.enabled(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final settle = math.sin(t * math.pi) * 0.06;
        return Transform.rotate(
          angle: -0.05 + settle,
          child: BrushMark(size: widget.size, progress: t),
        );
      },
    );
  }
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.markSize = 24, this.fontSize = 25, this.onTap});
  final double markSize;
  final double fontSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        BrushMark(size: markSize),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
          'Freehand',
          style: TextStyle(
            fontFamily: 'Fraunces',
            fontSize: fontSize,
            height: 1,
            letterSpacing: -0.8,
            fontWeight: FontWeight.w600,
            color: context.colors.ink,
            fontVariations: const [FontVariation('wght', 600), FontVariation('opsz', 40)],
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        ),
      ],
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
  }
}
