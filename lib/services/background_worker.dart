import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/escalation_level.dart';
import '../models/weekly_checkin.dart';
import 'widget_service.dart';
import 'notification_service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final yesterdayStr =
          DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 1)));

      final lastCompletedDate =
          prefs.getString(AppConstants.keyLastCompletedDate);
      int storedStreak = prefs.getInt(AppConstants.keyStreakCount) ?? 0;
      final isCompletedToday = (lastCompletedDate == todayStr);

      // Check if streak broke at midnight
      if (!isCompletedToday &&
          lastCompletedDate != null &&
          lastCompletedDate != yesterdayStr) {
        storedStreak = 0;
        await prefs.setInt(AppConstants.keyStreakCount, 0);
      }

      final startHour = prefs.getInt(AppConstants.keyEscalationStartHour) ??
          AppConstants.defaultEscalationStartHour;

      final config = EscalationConfig.calculate(
        isCompletedToday: isCompletedToday,
        now: now,
        startHour: startHour,
      );

      // Evaluate 7th-day weekly check-in reminder status
      final lastCheckInDate =
          prefs.getString(AppConstants.keyLastWeeklyCheckInDate);
      final cycleStartDate =
          prefs.getString(AppConstants.keyCheckInCycleStartDate) ?? todayStr;
      final isCheckInDue = WeeklyCheckInSchedule.isDue(
        now: now,
        lastCheckInDateStr: lastCheckInDate,
        cycleStartDateStr: cycleStartDate,
        currentStreak: storedStreak,
      );

      // Update native Android 2x1 Home Screen Widget
      await WidgetService.updateNativeWidget(
        streakCount: storedStreak,
        config: config,
        isCompletedToday: isCompletedToday,
        isWeeklyCheckInDue: isCheckInDue,
      );

      // Trigger recurring 7th-day check-in reminder until completed
      if (isCheckInDue) {
        final lastReminderMs =
            prefs.getInt(AppConstants.keyLastCheckInReminderTs) ?? 0;
        final lastReminder =
            DateTime.fromMillisecondsSinceEpoch(lastReminderMs);
        final elapsed = now.difference(lastReminder);

        if (lastReminderMs == 0 ||
            elapsed >= AppConstants.recurringCheckInReminderCooldown) {
          final notificationService = NotificationService();
          await notificationService.init();
          final cycleDay = WeeklyCheckInSchedule.cycleDayNumber(
            now: now,
            lastCheckInDateStr: lastCheckInDate,
            cycleStartDateStr: cycleStartDate,
          );
          await notificationService.showWeeklyCheckInReminder(
            cycleDay: cycleDay < 7 ? 7 : cycleDay,
          );
          await prefs.setInt(
            AppConstants.keyLastCheckInReminderTs,
            now.millisecondsSinceEpoch,
          );
        }
      }

      // Check if hourly workout escalation notifications are enabled
      final notificationsEnabled =
          prefs.getBool(AppConstants.keyHourlyNotificationsEnabled) ?? false;
      if (notificationsEnabled && !isCompletedToday && now.hour >= startHour) {
        final notificationService = NotificationService();
        await notificationService.init();
        await notificationService.showEscalationNotification(
          config: config,
          streakCount: storedStreak,
        );
      }

      return Future.value(true);
    } catch (e) {
      if (kDebugMode) {
        print('Error in background escalation worker: $e');
      }
      return Future.value(false);
    }
  });
}

class BackgroundWorkerManager {
  static Future<void> initialize() async {
    if (kIsWeb) return; // Background workmanager is Android/mobile-only
    try {
      await Workmanager().initialize(callbackDispatcher);

      // Register periodic background task (offline, no network required)
      await Workmanager().registerPeriodicTask(
        AppConstants.backgroundTaskHourlyCheck,
        AppConstants.backgroundTaskHourlyCheck,
        tag: AppConstants.backgroundTaskTag,
        frequency: const Duration(minutes: 15), // checks frequently to catch hourly & 7th-day reminders
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } catch (e) {
      if (kDebugMode) {
        print('Background worker initialization failed: $e');
      }
    }
  }

  static Future<void> cancelAll() async {
    if (kIsWeb) return;
    try {
      await Workmanager().cancelAll();
    } catch (_) {}
  }
}
