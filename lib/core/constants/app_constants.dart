class AppConstants {
  // App Identifiers
  static const String appName = 'RepRage';
  static const String mascotName = 'Max';
  static const String appGroupId = 'group.com.reprage.reprage';
  static const String androidWidgetProvider = 'StreakWidgetProvider';

  // SharedPreferences & HomeWidget Keys
  static const String keyStreakCount = 'widget_streak_count';
  static const String keyWidgetStatusText = 'widget_status_text';
  static const String keyWidgetLevel = 'widget_level';
  static const String keyWidgetColorHex = 'widget_color_hex';
  static const String keyWidgetGradientHex = 'widget_gradient_hex';
  static const String keyWidgetAsset = 'widget_asset';
  static const String keyIsCompletedToday = 'widget_is_completed_today';
  static const String keyLastCompletedDate = 'widget_last_completed_date';
  static const String keyEscalationStartHour = 'pref_escalation_start_hour';
  static const String keyHourlyNotificationsEnabled = 'pref_hourly_notifications_enabled';
  static const String keyDeepLinkPayload = 'reprage://log_workout';

  // Workmanager background task
  static const String backgroundTaskHourlyCheck = 'com.reprage.hourly_escalation_check';
  static const String backgroundTaskTag = 'reprage_escalation_sync';

  // Default values
  static const int defaultEscalationStartHour = 16; // 4:00 PM
  static const int defaultCutoffHour = 22; // 10:00 PM
}

enum WorkoutCategory {
  strength,
  cardio,
  core,
  walk,
}

extension WorkoutCategoryExtension on WorkoutCategory {
  String get displayName {
    switch (this) {
      case WorkoutCategory.strength:
        return 'Strength';
      case WorkoutCategory.cardio:
        return 'Cardio';
      case WorkoutCategory.core:
        return 'Core / Abs';
      case WorkoutCategory.walk:
        return 'Mobility / Walk';
    }
  }

  String get id {
    switch (this) {
      case WorkoutCategory.strength:
        return 'strength';
      case WorkoutCategory.cardio:
        return 'cardio';
      case WorkoutCategory.core:
        return 'core';
      case WorkoutCategory.walk:
        return 'walk';
    }
  }

  static WorkoutCategory fromId(String id) {
    switch (id) {
      case 'strength':
        return WorkoutCategory.strength;
      case 'cardio':
        return WorkoutCategory.cardio;
      case 'core':
        return WorkoutCategory.core;
      case 'walk':
      default:
        return WorkoutCategory.walk;
    }
  }
}
