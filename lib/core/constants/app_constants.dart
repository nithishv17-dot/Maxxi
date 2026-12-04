class AppConstants {
  // App Identifiers
  static const String appName = 'Maxxi';
  static const String mascotName = 'Maxxi';
  static const String appGroupId = 'group.com.maxxi.maxxi';
  static const String androidWidgetProvider = 'StreakWidgetProvider';

  // SharedPreferences & HomeWidget Keys
  static const String keyStreakCount = 'widget_streak_count';
  static const String keyWidgetStatusText = 'widget_status_text';
  static const String keyWidgetLevel = 'widget_level';
  static const String keyWidgetColorHex = 'widget_color_hex';
  static const String keyWidgetGradientHex = 'widget_gradient_hex';
  static const String keyWidgetAsset = 'widget_asset';
  static const String keyWidgetBgAsset = 'widget_bg_asset';
  static const String keyWidgetCharacterAsset = 'widget_character_asset';
  static const String keyIsCompletedToday = 'widget_is_completed_today';
  static const String keyLastCompletedDate = 'widget_last_completed_date';
  static const String keyEscalationStartHour = 'pref_escalation_start_hour';
  static const String keyHourlyNotificationsEnabled = 'pref_hourly_notifications_enabled';
  static const String keyDeepLinkPayload = 'maxxi://log_workout';
  static const String keyCheckInDeepLinkPayload = 'maxxi://weekly_checkin';

  // Weekly Check-In & Reminder keys
  static const String keyCheckInCycleStartDate = 'pref_checkin_cycle_start_date';
  static const String keyLastWeeklyCheckInDate = 'pref_last_weekly_checkin_date';
  static const String keyLastCheckInReminderTs = 'pref_last_checkin_reminder_ts';
  static const String keyWidgetCheckInDue = 'widget_checkin_due';

  // Authentication & Cloud Sync keys
  static const String keyAuthToken = 'auth_jwt_token';
  static const String keyAuthUserJson = 'auth_user_profile_json';
  static const String keyActiveUserId = 'auth_active_user_id';
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue:
        '57219954065-ntq2tpaj57jgqcqivedd09cjfaqnl6e1.apps.googleusercontent.com',
  );
  static const String apiBaseUrlEnv = String.fromEnvironment(
    'MAXXI_API_URL',
    defaultValue: 'https://maxxi-rho.vercel.app',
  );

  // Workmanager background task
  static const String backgroundTaskHourlyCheck = 'com.maxxi.hourly_escalation_check';
  static const String backgroundTaskTag = 'maxxi_escalation_sync';

  // Default values
  static const int defaultEscalationStartHour = 16; // 4:00 PM
  static const int defaultCutoffHour = 22; // 10:00 PM
  static const int weeklyCheckInIntervalDays = 7;
  static const Duration recurringCheckInReminderCooldown = Duration(hours: 2);

  /// Returns a cache key isolated to [userId] (or `'guest'` when unauthenticated).
  static String scopedUserKey(String baseKey, String? userId) {
    final uid = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : 'guest';
    return '${baseKey}_$uid';
  }
}

enum WorkoutCategory {
  chestTriceps,
  backBiceps,
  shoulderCardio,
  legsForearms,
}

extension WorkoutCategoryExtension on WorkoutCategory {
  String get displayName {
    switch (this) {
      case WorkoutCategory.chestTriceps:
        return 'Chest & Triceps';
      case WorkoutCategory.backBiceps:
        return 'Back & Biceps';
      case WorkoutCategory.shoulderCardio:
        return 'Shoulder & Cardio';
      case WorkoutCategory.legsForearms:
        return 'Legs & Forearms';
    }
  }

  String get id {
    switch (this) {
      case WorkoutCategory.chestTriceps:
        return 'chest_triceps';
      case WorkoutCategory.backBiceps:
        return 'back_biceps';
      case WorkoutCategory.shoulderCardio:
        return 'shoulder_cardio';
      case WorkoutCategory.legsForearms:
        return 'legs_forearms';
    }
  }

  static WorkoutCategory fromId(String id) {
    switch (id) {
      case 'chest_triceps':
      case 'strength':
        return WorkoutCategory.chestTriceps;
      case 'back_biceps':
      case 'core':
        return WorkoutCategory.backBiceps;
      case 'shoulder_cardio':
      case 'cardio':
        return WorkoutCategory.shoulderCardio;
      case 'legs_forearms':
      case 'walk':
      default:
        return WorkoutCategory.legsForearms;
    }
  }
}
