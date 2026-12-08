import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/i18n.dart';
import 'core/theme.dart';
import 'state/app_state.dart';
import 'ui/onboarding/onboarding_screen.dart';
import 'ui/shell/home_shell.dart';
import 'ui/common/brand.dart';

class FreehandApp extends StatelessWidget {
  const FreehandApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'Freehand',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent: state.accentColor),
      darkTheme: AppTheme.dark(accent: state.accentColor),
      themeMode: state.themeMode,
      locale: state.locale,
      localeListResolutionCallback: (locales, supported) {
        for (final locale in locales ?? const <Locale>[]) {
          if (locale.languageCode == 'ru') return const Locale('ru');
          if (locale.languageCode == 'en') return const Locale('en');
        }
        return const Locale('en');
      },
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const RootGate(),
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.ready) return const HomeShell();
    if (state.manual && state.client == null && state.error != null) {
      return _Disconnected(onRetry: state.refresh, onReset: state.logoutManual);
    }
    if (state.runtime.failed || state.runtime.error != null || (state.runtime.phase == 'notInstalled' && state.error != null)) {
      return _Disconnected(onRetry: state.installAndStart, onReset: state.logoutManual);
    }
    // The engine is up but the UI could not load its state. Reconnect to the same server
    // instead of dropping to onboarding, which would start a second engine.
    if (state.runtime.running && !state.ready) {
      return _Disconnected(onRetry: state.retryConnection, onReset: state.logoutManual);
    }
    return const OnboardingScreen();
  }
}

class _Disconnected extends StatelessWidget {
  const _Disconnected({required this.onRetry, required this.onReset});
  final Future<void> Function() onRetry;
  final Future<void> Function() onReset;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final state = context.read<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrushMark(size: 46),
                const SizedBox(height: 22),
                Text(tr(context, 'Freehand could not start', 'Freehand не запустился'), style: context.text.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Text(
                  state.error ?? tr(context, 'The local engine is not answering. Try again — the first start can take a moment.', 'Локальный движок не отвечает. Попробуй ещё раз — первый запуск может занять время.'),
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 26),
                FilledButton(
                  onPressed: () => onRetry(),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.bg,
                    minimumSize: const Size(220, 52),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(tr(context, 'Try again', 'Попробовать снова')),
                ),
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
                            child: SelectableText(log.isEmpty ? 'The engine has not written a log yet.' : log,
                                style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.4)),
                          ),
                        ),
                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Close', 'Закрыть')))],
                      ),
                    );
                  },
                  child: Text(tr(context, 'Show engine log', 'Показать лог движка')),
                ),
                TextButton(onPressed: () => onReset(), child: Text(tr(context, 'Connect to a server instead', 'Подключиться к серверу'))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
