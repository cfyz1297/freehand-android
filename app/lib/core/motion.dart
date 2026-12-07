import 'package:flutter/material.dart';

/// One place for the app's timing, with the system "remove animations" switch respected.
class AppMotion {
  static const fast = Duration(milliseconds: 130);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 420);
  static const splash = Duration(milliseconds: 900);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve spring = Cubic(0.2, 0.9, 0.2, 1.05);

  static bool enabled(BuildContext context) => !MediaQuery.disableAnimationsOf(context);
  static Duration of(BuildContext context, Duration duration) =>
      enabled(context) ? duration : Duration.zero;

  static Widget fadeSlide(BuildContext context, {required Widget child, double offset = 10, Duration? duration}) {
    if (!enabled(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration ?? base,
      curve: enter,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, (1 - t) * offset), child: child),
      ),
      child: child,
    );
  }
}
