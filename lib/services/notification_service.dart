import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/constants/app_constants.dart';
import '../models/escalation_level.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<String> _tapPayloadController =
      StreamController<String>.broadcast();
  Stream<String> get tapPayloadStream => _tapPayloadController.stream;

  String? _pendingLaunchPayload;
  String? consumePendingLaunchPayload() {
    final payload = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    return payload;
  }

  static const String channelId = 'reprage_escalation_channel';
  static const String channelName = 'Streak Accountability Alerts';
  static const String channelDescription =
      'Hourly escalation nudges from Maxxi to keep your workout streak alive.';

  static const String checkInChannelId = 'reprage_weekly_checkin_channel';
  static const String checkInChannelName = '7th-Day Weekly Check-In Reminders';
  static const String checkInChannelDescription =
      'Recurring reminders on day 7 until your weekly physique photo and weight check-in are completed.';
  static const int weeklyCheckInNotificationId = 700;

  Future<void> init() async {
    if (kIsWeb) return; // Push notifications are Android/mobile-only
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _tapPayloadController.add(payload);
        }
      },
    );

    // Check if app was cold-launched by tapping a notification
    final launchDetails =
        await _notificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
      final payload = launchDetails.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        _pendingLaunchPayload = payload;
      }
    }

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
      payload: AppConstants.keyDeepLinkPayload,
    );
  }

  /// Shows and schedules recurring 7th-day check-in reminders until completed.
  Future<void> showWeeklyCheckInReminder({
    required int cycleDay,
  }) async {
    if (kIsWeb) return;

    const androidDetails = AndroidNotificationDetails(
      checkInChannelId,
      checkInChannelName,
      channelDescription: checkInChannelDescription,
      importance: Importance.max,
      priority: Priority.max,
      ongoing: false,
      autoCancel: false,
      showWhen: true,
      color: Color(0xFFFF6B00),
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      id: weeklyCheckInNotificationId,
      title: '📸 Day $cycleDay Weekly Check-In Due',
      body: 'Swipe into camera to capture your body photo & log weight to clear this reminder.',
      notificationDetails: notificationDetails,
      payload: AppConstants.keyCheckInDeepLinkPayload,
    );
  }

  Future<void> cancelWeeklyCheckInReminder() async {
    if (kIsWeb) return;
    await _notificationsPlugin.cancel(id: weeklyCheckInNotificationId);
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _notificationsPlugin.cancelAll();
  }
}
