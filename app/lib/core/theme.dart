import 'dart:ui' show FontVariation;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Warm paper, ink and a brush full of colour: Freehand's identity, tuned for a phone.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.hairline,
    required this.accent,
    required this.accentSoft,
    required this.violet,
    required this.blue,
    required this.danger,
    required this.warning,
    required this.success,
    required this.codeBg,
    required this.shadow,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color hairline;
  final Color accent;
  final Color accentSoft;
  final Color violet;
  final Color blue;
  final Color danger;
  final Color warning;
  final Color success;
  final Color codeBg;
  final Color shadow;

  static const light = AppPalette(
    bg: Color(0xFFF7F5F0),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF0EDE6),
    ink: Color(0xFF171613),
    muted: Color(0xFF6E6A61),
    faint: Color(0xFF9B968B),
    hairline: Color(0xFFE5E1D8),
    accent: Color(0xFFF26A1B),
    accentSoft: Color(0xFFFFE9D8),
    violet: Color(0xFF6D4AFF),
    blue: Color(0xFF2D8CFF),
    danger: Color(0xFFD93A3A),
    warning: Color(0xFFB7791F),
    success: Color(0xFF2F8F5B),
    codeBg: Color(0xFFF2EFE8),
    shadow: Color(0x14000000),
  );

  static const dark = AppPalette(
    bg: Color(0xFF0C0C0D),
    surface: Color(0xFF151516),
    surfaceAlt: Color(0xFF1D1D20),
    ink: Color(0xFFF6F3EC),
    muted: Color(0xFFA09B91),
    faint: Color(0xFF6F6B63),
    hairline: Color(0xFF27272B),
    accent: Color(0xFFFF8A3D),
    accentSoft: Color(0xFF2A1A10),
    violet: Color(0xFF9A82FF),
    blue: Color(0xFF6FB6FF),
    danger: Color(0xFFFF6B6B),
    warning: Color(0xFFE0A94C),
    success: Color(0xFF63C98D),
    codeBg: Color(0xFF1B1B1E),
    shadow: Color(0x66000000),
  );

  LinearGradient get brush => const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFFFFB23E), Color(0xFFFF5C5C), Color(0xFF8A5CFF), Color(0xFF36A7FF)],
      );

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? ink,
    Color? muted,
    Color? faint,
    Color? hairline,
    Color? accent,
    Color? accentSoft,
    Color? violet,
    Color? blue,
    Color? danger,
    Color? warning,
    Color? success,
    Color? codeBg,
    Color? shadow,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      hairline: hairline ?? this.hairline,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      violet: violet ?? this.violet,
      blue: blue ?? this.blue,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
      success: success ?? this.success,
      codeBg: codeBg ?? this.codeBg,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      violet: Color.lerp(violet, other.violet, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      success: Color.lerp(success, other.success, t)!,
      codeBg: Color.lerp(codeBg, other.codeBg, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}

extension AppThemeX on BuildContext {
  AppPalette get colors => Theme.of(this).extension<AppPalette>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppSpace {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x5 = 20.0;
  static const x6 = 24.0;
  static const x7 = 32.0;
  static const x8 = 40.0;
  static const page = 18.0;
  static const reading = 760.0;
}

class AppRadius {
  static const row = 14.0;
  static const card = 20.0;
  static const composer = 26.0;
  static const sheet = 28.0;
  static const pill = 999.0;
}

class AppTheme {
  static ThemeData light({Color accent = const Color(0xFFF26A1B)}) =>
      _build(AppPalette.light, Brightness.light, accent);

  static ThemeData dark({Color accent = const Color(0xFFFF8A3D)}) =>
      _build(AppPalette.dark, Brightness.dark, accent);

  static ThemeData _build(AppPalette p, Brightness brightness, Color accent) {
    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness).copyWith(
      primary: accent,
      onPrimary: brightness == Brightness.dark ? const Color(0xFF1B1208) : Colors.white,
      secondary: p.violet,
      surface: p.surface,
      onSurface: p.ink,
      error: p.danger,
      outlineVariant: p.hairline,
    );
    final base = ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bg,
      fontFamily: 'Manrope',
      visualDensity: VisualDensity.standard,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
    TextStyle serif(double size, {double weight = 520, double height = 1.08, Color? color}) => TextStyle(
          fontFamily: 'Fraunces',
          fontSize: size,
          height: height,
          letterSpacing: -0.4,
          color: color ?? p.ink,
          fontVariations: [FontVariation('wght', weight), const FontVariation('opsz', 32)],
        );
    return base.copyWith(
      extensions: [p],
      textTheme: base.textTheme.apply(fontFamily: 'Manrope', bodyColor: p.ink, displayColor: p.ink).copyWith(
            displayLarge: serif(40, weight: 540),
            displayMedium: serif(33, weight: 540),
            displaySmall: serif(28, weight: 540),
            headlineLarge: serif(25, weight: 560, height: 1.15),
            headlineMedium: serif(22, weight: 560, height: 1.18),
            headlineSmall: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 18,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: p.ink,
            ),
            titleLarge: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: p.ink,
            ),
            titleMedium: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
            bodyLarge: TextStyle(fontFamily: 'Manrope', fontSize: 15.5, height: 1.55, color: p.ink),
            bodyMedium: TextStyle(fontFamily: 'Manrope', fontSize: 14, height: 1.5, color: p.ink),
            bodySmall: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45, color: p.muted),
            labelLarge: const TextStyle(fontFamily: 'Manrope', fontSize: 14, fontWeight: FontWeight.w700),
            labelMedium: TextStyle(fontFamily: 'Manrope', fontSize: 12, fontWeight: FontWeight.w600, color: p.muted),
            labelSmall: TextStyle(fontFamily: 'Manrope', fontSize: 11, fontWeight: FontWeight.w600, color: p.faint),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: p.ink,
        ),
        iconTheme: IconThemeData(color: p.ink, size: 21),
      ),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 0.7, space: 0.7),
      iconTheme: IconThemeData(color: p.ink, size: 21),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      }),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        hintStyle: TextStyle(color: p.faint, fontSize: 15, fontWeight: FontWeight.w500),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.dark ? const Color(0xFF2A2A2E) : const Color(0xFF232220),
        contentTextStyle: const TextStyle(fontFamily: 'Manrope', color: Colors.white, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.bg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        showDragHandle: false,
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: accent, selectionColor: accent.withOpacity(0.18)),
    );
  }
}

class AppTypography {
  static const mono = 'JetBrainsMono';
  static TextStyle code(AppPalette p, {double size = 12.5}) =>
      TextStyle(fontFamily: mono, fontSize: size, height: 1.5, color: p.ink);
}
