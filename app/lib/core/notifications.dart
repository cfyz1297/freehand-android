import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local notifications for turns that finish while the app is not in front.
class Notifications {
  Notifications._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _channel = AndroidNotificationChannel(
    'freehand_turns',
    'Finished turns',
    description: 'Tells you when Freehand has finished a task',
    importance: Importance.high,
  );

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      const android = AndroidInitializationSettings('@drawable/ic_notification');
      const settings = InitializationSettings(android: android);
      await _plugin.initialize(settings: settings);
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);
      await androidPlugin?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      // Notifications are optional; a locked-down Android build can refuse them.
    }
  }

  static Future<void> failed(String message) async {
    if (!_ready) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final ru = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ru';
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) return;
    try {
      await _plugin.show(
        id: 42,
        title: ru ? 'Freehand: ошибка' : 'Freehand error',
        body: message.trim().isEmpty ? (ru ? 'Ход завершился с ошибкой.' : 'The turn failed.') : message.trim(),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'freehand_turns',
            'Finished turns',
            channelDescription: 'Tells you when Freehand has finished a task',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> turnFinished(String title) async {
    if (!_ready) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final ru = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ru';
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) return;
    try {
      await _plugin.show(
        id: 41,
        title: ru ? 'Freehand завершил' : 'Freehand finished',
        body: title.trim().isEmpty ? (ru ? 'Задача готова.' : 'The task is ready.') : title,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'freehand_turns',
            'Finished turns',
            channelDescription: 'Tells you when Freehand has finished a task',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }
}
