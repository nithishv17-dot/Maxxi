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

  /// Hydrates local SQLite + SharedPreferences caches strictly scoped to [userId].
  Future<void> hydrateLocalFromCloud(
    Map<String, dynamic> statePayload, {
    required String userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await _db.setActiveUserId(userId);

    // Ensure zero previous or leftover local entries leak into this user's view
    await clearScopedPreferences(prefs, userId: userId);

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
    final rawSetDatesByCat = statePayload['exerciseSetDatesByCategory'];
    final rawSetHistoryByCat = statePayload['exerciseSetHistoryByCategory'];
    final mergedHistory = <String, List<dynamic>>{};
    if (rawSetsByCat is Map) {
      for (final entry in rawSetsByCat.entries) {
        final categoryId = entry.key.toString();
        if (entry.value is Map) {
          await prefs.setString(
            AppConstants.scopedUserKey('maxxi_logged_sets_$categoryId', userId),
            jsonEncode(entry.value),
          );
          final catUpdatedAt = rawSetDatesByCat is Map
              ? rawSetDatesByCat[categoryId]?.toString()
              : null;
          if (catUpdatedAt != null && catUpdatedAt.isNotEmpty) {
            final exDateMap = <String, String>{};
            for (final exKey in (entry.value as Map).keys) {
              exDateMap[exKey.toString()] = catUpdatedAt;
            }
            await prefs.setString(
              AppConstants.scopedUserKey(
                'maxxi_logged_set_dates_$categoryId',
                userId,
              ),
              jsonEncode(exDateMap),
            );
          }

          final catHist = rawSetHistoryByCat is Map
              ? rawSetHistoryByCat[categoryId]
              : null;
          if (catHist is Map) {
            for (final hEntry in catHist.entries) {
              if (hEntry.value is List) {
                mergedHistory[hEntry.key.toString()] =
                    List<dynamic>.from(hEntry.value as List);
              }
            }
          } else if (catUpdatedAt != null && catUpdatedAt.isNotEmpty) {
            // Legacy cloud sets without per-session history: create a single session on updatedAt
            final parsedTs = DateTime.tryParse(catUpdatedAt) ?? DateTime.now();
            final dateStr =
                '${parsedTs.year.toString().padLeft(4, '0')}-${parsedTs.month.toString().padLeft(2, '0')}-${parsedTs.day.toString().padLeft(2, '0')}';
            for (final exEntry in (entry.value as Map).entries) {
              final sets = exEntry.value;
              if (sets is List && sets.isNotEmpty) {
                mergedHistory[exEntry.key.toString()] = [
                  {
                    'exerciseId': exEntry.key.toString(),
                    'categoryId': categoryId,
                    'dateString': dateStr,
                    'timestamp': parsedTs.toIso8601String(),
                    'sets': sets.map((s) => s.toString()).toList(),
                  }
                ];
              }
            }
          }
        }
      }
    }
    if (mergedHistory.isNotEmpty) {
      await prefs.setString(
        AppConstants.scopedUserKey('maxxi_exercise_history', userId),
        jsonEncode(mergedHistory),
      );
    }

    final streakMap = statePayload['streak'];
    if (streakMap is Map) {
      final streakCount = (streakMap['streakCount'] as num?)?.toInt() ?? 0;
      await prefs.setInt(
        AppConstants.scopedUserKey(AppConstants.keyStreakCount, userId),
        streakCount,
      );

      final lastCompleted = streakMap['lastCompletedDate']?.toString();
      if (lastCompleted != null && lastCompleted.isNotEmpty) {
        await prefs.setString(
          AppConstants.scopedUserKey(AppConstants.keyLastCompletedDate, userId),
          lastCompleted,
        );
      }

      final cycleStart = streakMap['checkInCycleStartDate']?.toString();
      if (cycleStart != null && cycleStart.isNotEmpty) {
        await prefs.setString(
          AppConstants.scopedUserKey(AppConstants.keyCheckInCycleStartDate, userId),
          cycleStart,
        );
      }

      final lastWeekly = streakMap['lastWeeklyCheckInDate']?.toString();
      if (lastWeekly != null && lastWeekly.isNotEmpty) {
        await prefs.setString(
          AppConstants.scopedUserKey(AppConstants.keyLastWeeklyCheckInDate, userId),
          lastWeekly,
        );
      }

      final escHour = (streakMap['escalationStartHour'] as num?)?.toInt();
      if (escHour != null) {
        await prefs.setInt(
          AppConstants.scopedUserKey(AppConstants.keyEscalationStartHour, userId),
          escHour,
        );
      }

      final hourlyEnabled = streakMap['hourlyNotificationsEnabled'] as bool?;
      if (hourlyEnabled != null) {
        await prefs.setBool(
          AppConstants.scopedUserKey(
            AppConstants.keyHourlyNotificationsEnabled,
            userId,
          ),
          hourlyEnabled,
        );
      }
    }
  }

  /// Clears user-scoped SharedPreferences and SQLite data on logout or account switch.
  Future<void> clearLocalUserCache({String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    await clearScopedPreferences(prefs, userId: userId ?? _db.activeUserId);
    await _db.clearAllUserData(targetUserId: userId);
  }

  Future<void> clearScopedPreferences(
    SharedPreferences prefs, {
    String? userId,
  }) async {
    final scopes = <String?>{
      userId,
      _db.activeUserId,
      'guest',
    };

    const userPrefKeys = [
      AppConstants.keyStreakCount,
      AppConstants.keyLastCompletedDate,
      AppConstants.keyCheckInCycleStartDate,
      AppConstants.keyLastWeeklyCheckInDate,
      AppConstants.keyLastCheckInReminderTs,
      AppConstants.keyEscalationStartHour,
      AppConstants.keyHourlyNotificationsEnabled,
      'maxxi_exercise_history',
      'maxxi_last_workout_summary',
      'reprage_last_workout_summary',
    ];

    // Remove legacy unscoped keys too so pre-auth data cannot leak
    for (final baseKey in userPrefKeys) {
      await prefs.remove(baseKey);
      for (final scope in scopes) {
        await prefs.remove(AppConstants.scopedUserKey(baseKey, scope));
      }
    }

    for (final cat in WorkoutCategory.values) {
      final baseSetKey = 'maxxi_logged_sets_${cat.id}';
      final baseDateKey = 'maxxi_logged_set_dates_${cat.id}';
      await prefs.remove(baseSetKey);
      await prefs.remove(baseDateKey);
      await prefs.remove('reprage_logged_sets_${cat.id}');
      for (final scope in scopes) {
        await prefs.remove(AppConstants.scopedUserKey(baseSetKey, scope));
        await prefs.remove(AppConstants.scopedUserKey(baseDateKey, scope));
      }
    }
  }

  Future<bool> fetchAndHydrateState({required String userId}) async {
    final token = await _getAuthToken();
    if (token == null) return false;
    try {
      final payload = await _api.request('GET', '/api/state', token: token);
      await hydrateLocalFromCloud(payload, userId: userId);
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
    Map<String, List<Map<String, dynamic>>>? history,
  }) async {
    final token = await _getAuthToken();
    if (token == null) return;
    try {
      await _api.request(
        'PUT',
        '/api/exercise-sets/$categoryId',
        token: token,
        body: {
          'exercises': exercises,
          'history': ?history,
        },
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
