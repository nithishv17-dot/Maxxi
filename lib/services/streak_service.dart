import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/escalation_level.dart';
import '../models/workout_entry.dart';
import '../models/streak_state.dart';
import '../models/weekly_checkin.dart';
import 'database_service.dart';
import 'cloud_sync_service.dart';
import 'widget_service.dart';
import 'notification_service.dart';

class StreakService extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  final CloudSyncService _cloudSync = CloudSyncService();
  final NotificationService _notifications = NotificationService();

  StreakState _state = const StreakState(
    streakCount: 0,
    isCompletedToday: false,
    escalationConfig: EscalationConfig.level1,
  );

  int _escalationStartHour = AppConstants.defaultEscalationStartHour;
  bool _hourlyNotificationsEnabled = false;
  bool _isInitialized = false;

  // Weekly Check-In state
  bool _isWeeklyCheckInDue = false;
  bool _isCheckInSimulated = false;
  int _daysUntilNextCheckIn = 6;
  int _checkInCycleDay = 1;
  WeeklyCheckIn? _latestCheckIn;
  List<WeeklyCheckIn> _checkIns = [];

  StreakState get state => _state;
  int get streakCount => _state.streakCount;
  bool get isCompletedToday => _state.isCompletedToday;
  EscalationConfig get currentLevel => _state.escalationConfig;
  int get escalationStartHour => _escalationStartHour;
  bool get hourlyNotificationsEnabled => _hourlyNotificationsEnabled;
  bool get isInitialized => _isInitialized;

  bool get isWeeklyCheckInDue => _isWeeklyCheckInDue || _isCheckInSimulated;
  bool get isCheckInSimulated => _isCheckInSimulated;
  int get daysUntilNextCheckIn =>
      _isCheckInSimulated ? 0 : _daysUntilNextCheckIn;
  int get checkInCycleDay => _isCheckInSimulated ? 7 : _checkInCycleDay;
  WeeklyCheckIn? get latestCheckIn => _latestCheckIn;
  List<WeeklyCheckIn> get checkIns => List.unmodifiable(_checkIns);

  static String formatDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  String _scopedPrefKey(String baseKey) =>
      AppConstants.scopedUserKey(baseKey, _db.activeUserId);

  Future<void> init() async {
    if (_isInitialized) return;
    final prefs = await SharedPreferences.getInstance();

    _escalationStartHour = prefs.getInt(_scopedPrefKey(AppConstants.keyEscalationStartHour)) ??
        AppConstants.defaultEscalationStartHour;
    _hourlyNotificationsEnabled =
        prefs.getBool(_scopedPrefKey(AppConstants.keyHourlyNotificationsEnabled)) ?? false;

    await refreshStreakState();
    _isInitialized = true;
    notifyListeners();
  }

  /// Reloads preferences, database records, and streak state after auth changes or cloud sync.
  Future<void> reloadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    _escalationStartHour = prefs.getInt(_scopedPrefKey(AppConstants.keyEscalationStartHour)) ??
        AppConstants.defaultEscalationStartHour;
    _hourlyNotificationsEnabled =
        prefs.getBool(_scopedPrefKey(AppConstants.keyHourlyNotificationsEnabled)) ?? false;
    _isCheckInSimulated = false;
    _isWeeklyCheckInDue = false;
    _daysUntilNextCheckIn = 6;
    _checkInCycleDay = 1;
    _latestCheckIn = null;
    _checkIns = [];
    await refreshStreakState();
  }

  /// Evaluates the streak status, weekly check-in schedule, DB, and syncs widget
  Future<void> refreshStreakState() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = formatDate(now);
    final yesterdayStr = formatDate(now.subtract(const Duration(days: 1)));

    // Read stored streak count & last completed date for active user
    int storedStreak = prefs.getInt(_scopedPrefKey(AppConstants.keyStreakCount)) ?? 0;
    String? lastCompletedDate =
        prefs.getString(_scopedPrefKey(AppConstants.keyLastCompletedDate));

    // Verify against local SQLite database
    final hasWorkoutToday = await _db.hasWorkoutOnDate(todayStr);

    if (hasWorkoutToday) {
      lastCompletedDate = todayStr;
      if (storedStreak == 0) {
        storedStreak = 1;
      }
      await prefs.setInt(_scopedPrefKey(AppConstants.keyStreakCount), storedStreak);
      await prefs.setString(_scopedPrefKey(AppConstants.keyLastCompletedDate), todayStr);
    } else {
      // Check if streak was broken (last completed was before yesterday)
      if (lastCompletedDate != null &&
          lastCompletedDate != todayStr &&
          lastCompletedDate != yesterdayStr) {
        storedStreak = 0;
        await prefs.setInt(_scopedPrefKey(AppConstants.keyStreakCount), 0);
      }
    }

    // Evaluate 7th-day check-in cycle & load saved check-ins
    await _refreshWeeklyCheckInState(prefs, now, todayStr, storedStreak);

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
      isWeeklyCheckInDue: isWeeklyCheckInDue,
    );

    // Trigger recurring reminder notification if Day 7 check-in is due
    await triggerRecurringCheckInReminderIfNeeded(prefs: prefs, now: now);

    notifyListeners();
  }

  Future<void> _refreshWeeklyCheckInState(
    SharedPreferences prefs,
    DateTime now,
    String todayStr,
    int currentStreak,
  ) async {
    _checkIns = await _db.getAllWeeklyCheckIns(limit: 50);
    _latestCheckIn = _checkIns.isNotEmpty ? _checkIns.first : null;

    String? lastCheckInDate =
        prefs.getString(_scopedPrefKey(AppConstants.keyLastWeeklyCheckInDate));
    if (lastCheckInDate == null && _latestCheckIn != null) {
      lastCheckInDate = _latestCheckIn!.dateString;
      await prefs.setString(
        _scopedPrefKey(AppConstants.keyLastWeeklyCheckInDate),
        lastCheckInDate,
      );
    }

    String? cycleStartDate =
        prefs.getString(_scopedPrefKey(AppConstants.keyCheckInCycleStartDate));
    if (cycleStartDate == null) {
      final earliestWorkout = await _db.getEarliestWorkoutDate();
      cycleStartDate = earliestWorkout ?? todayStr;
      await prefs.setString(
        _scopedPrefKey(AppConstants.keyCheckInCycleStartDate),
        cycleStartDate,
      );
    }

    _isWeeklyCheckInDue = WeeklyCheckInSchedule.isDue(
      now: now,
      lastCheckInDateStr: lastCheckInDate,
      cycleStartDateStr: cycleStartDate,
      currentStreak: currentStreak,
    );
    _daysUntilNextCheckIn = WeeklyCheckInSchedule.daysRemaining(
      now: now,
      lastCheckInDateStr: lastCheckInDate,
      cycleStartDateStr: cycleStartDate,
      currentStreak: currentStreak,
    );
    _checkInCycleDay = WeeklyCheckInSchedule.cycleDayNumber(
      now: now,
      lastCheckInDateStr: lastCheckInDate,
      cycleStartDateStr: cycleStartDate,
    );
  }

  /// Triggers a recurring 7th-day reminder notification until completed.
  Future<void> triggerRecurringCheckInReminderIfNeeded({
    SharedPreferences? prefs,
    DateTime? now,
    bool forceImmediate = false,
  }) async {
    if (!isWeeklyCheckInDue) return;

    final sp = prefs ?? await SharedPreferences.getInstance();
    final current = now ?? DateTime.now();
    final lastReminderMs =
        sp.getInt(_scopedPrefKey(AppConstants.keyLastCheckInReminderTs)) ?? 0;
    final elapsed = current.difference(
      DateTime.fromMillisecondsSinceEpoch(lastReminderMs),
    );

    if (forceImmediate ||
        lastReminderMs == 0 ||
        elapsed >= AppConstants.recurringCheckInReminderCooldown) {
      await _notifications.showWeeklyCheckInReminder(
        cycleDay: checkInCycleDay < 7 ? 7 : checkInCycleDay,
      );
      await sp.setInt(
        _scopedPrefKey(AppConstants.keyLastCheckInReminderTs),
        current.millisecondsSinceEpoch,
      );
    }
  }

  /// Persists a completed weekly check-in, clears recurring reminders, and resets the 7-day cycle.
  Future<WeeklyCheckIn> completeWeeklyCheckIn({
    required double weightValue,
    required String weightUnit,
    required String weightSource,
    required String bodyPhotoPath,
    String? scalePhotoPath,
    String? notes,
  }) async {
    final now = DateTime.now();
    final todayStr = formatDate(now);
    final prefs = await SharedPreferences.getInstance();

    final checkIn = WeeklyCheckIn(
      dateString: todayStr,
      timestamp: now,
      weightValue: weightValue,
      weightUnit: weightUnit,
      weightSource: weightSource,
      bodyPhotoPath: bodyPhotoPath,
      scalePhotoPath: scalePhotoPath,
      notes: notes,
      streakAtCheckIn: _state.streakCount,
    );

    final id = await _db.insertWeeklyCheckIn(checkIn);
    final saved = WeeklyCheckIn(
      id: id,
      dateString: checkIn.dateString,
      timestamp: checkIn.timestamp,
      weightValue: checkIn.weightValue,
      weightUnit: checkIn.weightUnit,
      weightSource: checkIn.weightSource,
      bodyPhotoPath: checkIn.bodyPhotoPath,
      scalePhotoPath: checkIn.scalePhotoPath,
      notes: checkIn.notes,
      streakAtCheckIn: checkIn.streakAtCheckIn,
    );

    await prefs.setString(_scopedPrefKey(AppConstants.keyLastWeeklyCheckInDate), todayStr);
    await prefs.setString(_scopedPrefKey(AppConstants.keyCheckInCycleStartDate), todayStr);
    await prefs.remove(_scopedPrefKey(AppConstants.keyLastCheckInReminderTs));

    _isCheckInSimulated = false;
    _isWeeklyCheckInDue = false;
    _daysUntilNextCheckIn = 7;
    _checkInCycleDay = 0;
    _checkIns = await _db.getAllWeeklyCheckIns(limit: 50);
    _latestCheckIn = _checkIns.isNotEmpty ? _checkIns.first : saved;

    await _notifications.cancelWeeklyCheckInReminder();

    await WidgetService.updateNativeWidget(
      streakCount: _state.streakCount,
      config: _state.escalationConfig,
      isCompletedToday: _state.isCompletedToday,
      isWeeklyCheckInDue: false,
    );

    await _cloudSync.pushWeeklyCheckIn(saved);

    notifyListeners();
    return saved;
  }

  /// Simulates the 7th-day check-in due state & fires a test reminder for verification.
  Future<void> simulateWeeklyCheckInDue() async {
    _isCheckInSimulated = true;
    await triggerRecurringCheckInReminderIfNeeded(forceImmediate: true);
    await WidgetService.updateNativeWidget(
      streakCount: _state.streakCount,
      config: _state.escalationConfig,
      isCompletedToday: _state.isCompletedToday,
      isWeeklyCheckInDue: true,
    );
    notifyListeners();
  }

  /// Logs a workout for today (strictly enforced to 1 completion per day)
  Future<void> logWorkout({
    required WorkoutCategory category,
    String? notes,
  }) async {
    final now = DateTime.now();
    final todayStr = formatDate(now);
    final prefs = await SharedPreferences.getInstance();

    // Enforce single daily completion rule
    final alreadyCompleted =
        (_state.isCompletedToday && !_state.isTestOverride) ||
            await _db.hasWorkoutOnDate(todayStr);
    if (alreadyCompleted) {
      return;
    }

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
      await prefs.setInt(_scopedPrefKey(AppConstants.keyStreakCount), newStreak);
      await prefs.setString(_scopedPrefKey(AppConstants.keyLastCompletedDate), todayStr);
    }

    // Ensure check-in cycle start date is anchored to first workout
    prefs.getString(_scopedPrefKey(AppConstants.keyCheckInCycleStartDate)) ??
        await prefs.setString(_scopedPrefKey(AppConstants.keyCheckInCycleStartDate), todayStr);

    await _refreshWeeklyCheckInState(prefs, now, todayStr, newStreak);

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
      isWeeklyCheckInDue: isWeeklyCheckInDue,
    );

    // 4. Trigger notifications if applicable
    if (_hourlyNotificationsEnabled) {
      await _notifications.showEscalationNotification(
        config: completedConfig,
        streakCount: newStreak,
      );
    }
    await triggerRecurringCheckInReminderIfNeeded(prefs: prefs, now: now);

    await _cloudSync.pushWorkout(entry: entry, streakCount: newStreak);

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
      isWeeklyCheckInDue: isWeeklyCheckInDue,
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
    _isCheckInSimulated = false;
    await refreshStreakState();
  }

  /// Toggle hourly push notifications
  Future<void> setHourlyNotificationsEnabled(bool enabled) async {
    _hourlyNotificationsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_scopedPrefKey(AppConstants.keyHourlyNotificationsEnabled), enabled);
    await _cloudSync.pushPreferences(hourlyNotificationsEnabled: enabled);
    notifyListeners();
  }

  /// Customize escalation start time (e.g., 4:00 PM / 16)
  Future<void> setEscalationStartHour(int hour) async {
    _escalationStartHour = hour;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_scopedPrefKey(AppConstants.keyEscalationStartHour), hour);
    await _cloudSync.pushPreferences(escalationStartHour: hour);
    await refreshStreakState();
  }
}
