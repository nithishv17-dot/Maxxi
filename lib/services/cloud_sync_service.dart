import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/weekly_checkin.dart';
import '../models/workout_entry.dart';
import 'api_client.dart';
import 'database_service.dart';

class CloudSyncService {
  static final CloudSyncService _instance = CloudSyncService._internal();
  factory CloudSyncService() => _instance;
  CloudSyncService._internal();

  final ApiClient _api = ApiClient();
  final DatabaseService _db = DatabaseService();

  Future<String?> _getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(AppConstants.keyAuthToken);
    if (token == null || token.isEmpty) return null;
    return token;
  }

  /// Hydrates local SQLite + SharedPreferences caches with cloud state scoped to the authenticated user.
  Future<void> hydrateLocalFromCloud(Map<String, dynamic> statePayload) async {
    final prefs = await SharedPreferences.getInstance();

    // Clear previous user's exercise set keys and summary before applying incoming state
    await clearScopedPreferences(prefs);

    final rawWorkouts = statePayload['workouts'];
    final workouts = <WorkoutEntry>[];
    if (rawWorkouts is List) {
      for (final item in rawWorkouts) {
        if (item is Map<String, dynamic>) {
          workouts.add(
            WorkoutEntry(
              category: WorkoutCategoryExtension.fromId(
                (item['category'] ?? '').toString(),
              ),
              dateString: (item['date_string'] ?? item['dateString'] ?? '').toString(),
              timestamp: DateTime.tryParse((item['timestamp'] ?? '').toString()) ??
                  DateTime.now(),
              notes: item['notes']?.toString(),
            ),
          );
        }
      }
    }
    await _db.replaceAllWorkouts(workouts);

    final rawCheckIns = statePayload['weeklyCheckIns'];
    final checkIns = <WeeklyCheckIn>[];
    if (rawCheckIns is List) {
      for (final item in rawCheckIns) {
        if (item is Map<String, dynamic>) {
          checkIns.add(
            WeeklyCheckIn(
              dateString: (item['date_string'] ?? item['dateString'] ?? '').toString(),
              timestamp: DateTime.tryParse((item['timestamp'] ?? '').toString()) ??
                  DateTime.now(),
              weightValue:
                  ((item['weight_value'] ?? item['weightValue']) as num?)?.toDouble() ??
                      0.0,
              weightUnit:
                  (item['weight_unit'] ?? item['weightUnit'] ?? 'kg').toString(),
              weightSource:
                  (item['weight_source'] ?? item['weightSource'] ?? 'manual')
                      .toString(),
              bodyPhotoPath:
                  (item['body_photo_path'] ?? item['bodyPhotoPath'] ?? 'cloud_checkin')
                      .toString(),
              scalePhotoPath:
                  (item['scale_photo_path'] ?? item['scalePhotoPath'])?.toString(),
              notes: item['notes']?.toString(),
              streakAtCheckIn:
                  ((item['streak_at_checkin'] ?? item['streakAtCheckIn']) as num?)
                          ?.toInt() ??
                      0,
            ),
          );
        }
      }
    }
    await _db.replaceAllWeeklyCheckIns(checkIns);

    final rawSetsByCat = statePayload['exerciseSetsByCategory'];
    if (rawSetsByCat is Map) {
      for (final entry in rawSetsByCat.entries) {
        final categoryId = entry.key.toString();
        if (entry.value is Map) {
          await prefs.setString(
            'reprage_logged_sets_$categoryId',
            jsonEncode(entry.value),
          );
        }
      }
    }

    final streakMap = statePayload['streak'];
    if (streakMap is Map) {
      final streakCount = (streakMap['streakCount'] as num?)?.toInt() ?? 0;
      await prefs.setInt(AppConstants.keyStreakCount, streakCount);

      final lastCompleted = streakMap['lastCompletedDate']?.toString();
      if (lastCompleted != null && lastCompleted.isNotEmpty) {
        await prefs.setString(AppConstants.keyLastCompletedDate, lastCompleted);
      }

      final cycleStart = streakMap['checkInCycleStartDate']?.toString();
      if (cycleStart != null && cycleStart.isNotEmpty) {
        await prefs.setString(AppConstants.keyCheckInCycleStartDate, cycleStart);
      }

      final lastWeekly = streakMap['lastWeeklyCheckInDate']?.toString();
      if (lastWeekly != null && lastWeekly.isNotEmpty) {
        await prefs.setString(AppConstants.keyLastWeeklyCheckInDate, lastWeekly);
      }

      final escHour = (streakMap['escalationStartHour'] as num?)?.toInt();
      if (escHour != null) {
        await prefs.setInt(AppConstants.keyEscalationStartHour, escHour);
      }

      final hourlyEnabled = streakMap['hourlyNotificationsEnabled'] as bool?;
      if (hourlyEnabled != null) {
        await prefs.setBool(
          AppConstants.keyHourlyNotificationsEnabled,
          hourlyEnabled,
        );
      }
    }
  }

  /// Removes user-specific local preferences & SQLite data when logging out.
  Future<void> clearLocalUserCache() async {
    final prefs = await SharedPreferences.getInstance();
    await clearScopedPreferences(prefs);
    await _db.clearAllUserData();
  }

  Future<void> clearScopedPreferences(SharedPreferences prefs) async {
    await prefs.remove(AppConstants.keyStreakCount);
    await prefs.remove(AppConstants.keyLastCompletedDate);
    await prefs.remove(AppConstants.keyCheckInCycleStartDate);
    await prefs.remove(AppConstants.keyLastWeeklyCheckInDate);
    await prefs.remove(AppConstants.keyLastCheckInReminderTs);
    await prefs.remove('reprage_last_workout_summary');
    for (final cat in WorkoutCategory.values) {
      await prefs.remove('reprage_logged_sets_${cat.id}');
    }
  }

  Future<bool> fetchAndHydrateState() async {
    final token = await _getAuthToken();
    if (token == null) return false;
    try {
      final payload = await _api.request('GET', '/api/state', token: token);
      await hydrateLocalFromCloud(payload);
      return true;
    } catch (e) {
      if (kDebugMode) {
        print('CloudSyncService.fetchAndHydrateState skipped: $e');
      }
      return false;
    }
  }

  Future<void> pushWorkout({
    required WorkoutEntry entry,
    required int streakCount,
  }) async {
    final token = await _getAuthToken();
    if (token == null) return;
    try {
      await _api.request(
        'POST',
        '/api/workouts',
        token: token,
        body: {
          'category': entry.category.id,
          'dateString': entry.dateString,
          'timestamp': entry.timestamp.toIso8601String(),
          'notes': entry.notes,
          'streakCount': streakCount,
        },
      );
    } catch (e) {
      if (kDebugMode) {
        print('CloudSyncService.pushWorkout deferred: $e');
      }
    }
  }

  Future<void> pushExerciseSets({
    required String categoryId,
    required Map<String, List<String>> exercises,
  }) async {
    final token = await _getAuthToken();
    if (token == null) return;
    try {
      await _api.request(
        'PUT',
        '/api/exercise-sets/$categoryId',
        token: token,
        body: {'exercises': exercises},
      );
    } catch (e) {
      if (kDebugMode) {
        print('CloudSyncService.pushExerciseSets deferred: $e');
      }
    }
  }

  Future<void> pushWeeklyCheckIn(WeeklyCheckIn checkIn) async {
    final token = await _getAuthToken();
    if (token == null) return;
    try {
      await _api.request(
        'POST',
        '/api/checkins',
        token: token,
        body: {
          'dateString': checkIn.dateString,
          'timestamp': checkIn.timestamp.toIso8601String(),
          'weightValue': checkIn.weightValue,
          'weightUnit': checkIn.weightUnit,
          'weightSource': checkIn.weightSource,
          'bodyPhotoPath': checkIn.bodyPhotoPath,
          'scalePhotoPath': checkIn.scalePhotoPath,
          'notes': checkIn.notes,
          'streakAtCheckIn': checkIn.streakAtCheckIn,
        },
      );
    } catch (e) {
      if (kDebugMode) {
        print('CloudSyncService.pushWeeklyCheckIn deferred: $e');
      }
    }
  }

  Future<void> pushPreferences({
    int? escalationStartHour,
    bool? hourlyNotificationsEnabled,
    int? streakCount,
    String? lastCompletedDate,
  }) async {
    final token = await _getAuthToken();
    if (token == null) return;
    try {
      await _api.request(
        'PUT',
        '/api/preferences',
        token: token,
        body: {
          'escalationStartHour': ?escalationStartHour,
          'hourlyNotificationsEnabled': ?hourlyNotificationsEnabled,
          'streakCount': ?streakCount,
          'lastCompletedDate': ?lastCompletedDate,
        },
      );
    } catch (e) {
      if (kDebugMode) {
        print('CloudSyncService.pushPreferences deferred: $e');
      }
    }
  }
}
