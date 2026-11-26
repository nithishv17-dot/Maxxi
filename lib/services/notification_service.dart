import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/escalation_level.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'reprage_escalation_channel';
  static const String channelName = 'Streak Accountability Alerts';
  static const String channelDescription =
      'Hourly escalation nudges from Max to keep your workout streak alive.';

  Future<void> init() async {
    if (kIsWeb) return; // Push notifications are Android/mobile-only
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        // Handled when user taps the notification
      },
    );

    // Request notification permissions for Android 13+
    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation?.requestNotificationsPermission();
  }

  Future<void> showEscalationNotification({
    required EscalationConfig config,
    required int streakCount,
  }) async {
    if (kIsWeb) return; // Push notifications are Android/mobile-only
    final title = config.level == RageLevel.completed
        ? '🔥 Streak Safe! ($streakCount days)'
        : '🔥 Level ${config.levelNumber}: ${config.statusText}';

    final body = config.subText;

    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      color: Color(0xFFFF6B00),
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      id: config.levelNumber,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: 'reprage://log_workout',
    );
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _notificationsPlugin.cancelAll();
  }
}
