import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/escalation_level.dart';
import '../models/workout_entry.dart';
import '../models/streak_state.dart';
import 'database_service.dart';
import 'widget_service.dart';
import 'notification_service.dart';

class StreakService extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  final NotificationService _notifications = NotificationService();

  StreakState _state = const StreakState(
    streakCount: 0,
    isCompletedToday: false,
    escalationConfig: EscalationConfig.level1,
  );

  int _escalationStartHour = AppConstants.defaultEscalationStartHour;
  bool _hourlyNotificationsEnabled = false;
  bool _isInitialized = false;

  StreakState get state => _state;
  int get streakCount => _state.streakCount;
  bool get isCompletedToday => _state.isCompletedToday;
  EscalationConfig get currentLevel => _state.escalationConfig;
  int get escalationStartHour => _escalationStartHour;
  bool get hourlyNotificationsEnabled => _hourlyNotificationsEnabled;
  bool get isInitialized => _isInitialized;

  static String formatDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  Future<void> init() async {
    if (_isInitialized) return;
    final prefs = await SharedPreferences.getInstance();

    _escalationStartHour = prefs.getInt(AppConstants.keyEscalationStartHour) ??
        AppConstants.defaultEscalationStartHour;
    _hourlyNotificationsEnabled =
        prefs.getBool(AppConstants.keyHourlyNotificationsEnabled) ?? false;

    await refreshStreakState();
    _isInitialized = true;
    notifyListeners();
  }

  /// Evaluates the streak status, checks DB, and updates widget
  Future<void> refreshStreakState() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = formatDate(now);
    final yesterdayStr = formatDate(now.subtract(const Duration(days: 1)));

    // Read stored streak count & last completed date
    int storedStreak = prefs.getInt(AppConstants.keyStreakCount) ?? 0;
    String? lastCompletedDate = prefs.getString(AppConstants.keyLastCompletedDate);

    // Verify against local SQLite database
    final hasWorkoutToday = await _db.hasWorkoutOnDate(todayStr);

    if (hasWorkoutToday) {
      lastCompletedDate = todayStr;
      if (storedStreak == 0) {
        storedStreak = 1;
      }
      await prefs.setInt(AppConstants.keyStreakCount, storedStreak);
      await prefs.setString(AppConstants.keyLastCompletedDate, todayStr);
    } else {
      // Check if streak was broken (last completed was before yesterday)
      if (lastCompletedDate != null &&
          lastCompletedDate != todayStr &&
          lastCompletedDate != yesterdayStr) {
        // Streak is broken!
        storedStreak = 0;
        await prefs.setInt(AppConstants.keyStreakCount, 0);
      }
    }

    final activeLevel = EscalationConfig.calculate(
      isCompletedToday: hasWorkoutToday,
      now: now,
      startHour: _escalationStartHour,
    );

    _state = StreakState(
      streakCount: storedStreak,
      isCompletedToday: hasWorkoutToday,
      lastCompletedDate: lastCompletedDate,
      escalationConfig: activeLevel,
      isTestOverride: false,
    );

    // Sync to native Android widget
    await WidgetService.updateNativeWidget(
      streakCount: _state.streakCount,
      config: _state.escalationConfig,
      isCompletedToday: _state.isCompletedToday,
    );

    notifyListeners();
  }

  /// Logs a workout for today
  Future<void> logWorkout({
    required WorkoutCategory category,
    String? notes,
  }) async {
    final now = DateTime.now();
    final todayStr = formatDate(now);
    final prefs = await SharedPreferences.getInstance();

    // 1. Insert into database
    final entry = WorkoutEntry(
      category: category,
      dateString: todayStr,
      timestamp: now,
      notes: notes,
    );
    await _db.insertWorkout(entry);

    // 2. Update streak rules:
    // If not already completed today, increment streak
    int newStreak = _state.streakCount;
    if (!_state.isCompletedToday) {
      newStreak += 1;
      await prefs.setInt(AppConstants.keyStreakCount, newStreak);
      await prefs.setString(AppConstants.keyLastCompletedDate, todayStr);
    }

    final completedConfig = EscalationConfig.completed;

    _state = StreakState(
      streakCount: newStreak,
      isCompletedToday: true,
      lastCompletedDate: todayStr,
      escalationConfig: completedConfig,
      isTestOverride: false,
    );

    // 3. Immediately switch widget to Completed State
    await WidgetService.updateNativeWidget(
      streakCount: newStreak,
      config: completedConfig,
      isCompletedToday: true,
    );

    // 4. Optionally trigger notification
    if (_hourlyNotificationsEnabled) {
      await _notifications.showEscalationNotification(
        config: completedConfig,
        streakCount: newStreak,
      );
    }

    notifyListeners();
  }

  /// Manually override widget level for testing & debugging (Levels 0..6)
  Future<void> testWidgetLevel(int levelNumber) async {
    final config = EscalationConfig.fromLevelNumber(levelNumber);
    final isComp = (levelNumber == 0);

    _state = _state.copyWith(
      escalationConfig: config,
      isCompletedToday: isComp,
      isTestOverride: true,
    );

    await WidgetService.updateNativeWidget(
      streakCount: _state.streakCount,
      config: config,
      isCompletedToday: isComp,
    );

    if (_hourlyNotificationsEnabled) {
      await _notifications.showEscalationNotification(
        config: config,
        streakCount: _state.streakCount,
      );
    }

    notifyListeners();
  }

  /// Resets from manual test mode back to current real-time state
  Future<void> resetTestOverride() async {
    await refreshStreakState();
  }

  /// Toggle hourly push notifications
  Future<void> setHourlyNotificationsEnabled(bool enabled) async {
    _hourlyNotificationsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyHourlyNotificationsEnabled, enabled);
    notifyListeners();
  }

  /// Customize escalation start time (e.g., 4:00 PM / 16)
  Future<void> setEscalationStartHour(int hour) async {
    _escalationStartHour = hour;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.keyEscalationStartHour, hour);
    await refreshStreakState();
  }
}
