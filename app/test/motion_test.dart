import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/motion.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/ui/common/fade_in.dart';

Widget wrap(Widget child, {required bool disableAnimations}) => MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('AppMotion respects the system remove-animations switch', (tester) async {
    bool? enabled;
    Duration? duration;
    Widget? directChild;
    await tester.pumpWidget(wrap(
      Builder(builder: (context) {
        enabled = AppMotion.enabled(context);
        duration = AppMotion.of(context, AppMotion.base);
        directChild = AppMotion.fadeSlide(context, child: const Text('plain'));
        return const SizedBox();
      }),
      disableAnimations: true,
    ));
    expect(enabled, isFalse);
    expect(duration, Duration.zero);
    expect(directChild, isA<Text>());
  });

  testWidgets('AppMotion animates when animations are enabled', (tester) async {
    bool? enabled;
    Duration? duration;
    Widget? animated;
    await tester.pumpWidget(wrap(
      Builder(builder: (context) {
        enabled = AppMotion.enabled(context);
        duration = AppMotion.of(context, AppMotion.base);
        animated = AppMotion.fadeSlide(context, child: const Text('animated'));
        return const SizedBox();
      }),
      disableAnimations: false,
    ));
    expect(enabled, isTrue);
    expect(duration, AppMotion.base);
    expect(animated, isA<TweenAnimationBuilder<double>>());
  });

  testWidgets('FadeSlideIn shows its child without a transition when animations are off', (tester) async {
    await tester.pumpWidget(wrap(
      const FadeSlideIn(index: 0, child: Text('static')),
      disableAnimations: true,
    ));
    expect(find.text('static'), findsOneWidget);
    expect(find.byType(AnimatedOpacity), findsNothing);
  });

  testWidgets('FadeSlideIn animates in when animations are on', (tester) async {
    await tester.pumpWidget(wrap(
      const FadeSlideIn(index: 0, child: Text('shown')),
      disableAnimations: false,
    ));
    expect(find.byType(AnimatedOpacity), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('shown'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
  });
}
