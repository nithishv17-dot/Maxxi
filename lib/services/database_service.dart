import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../core/constants/app_constants.dart';
import '../models/workout_entry.dart';
import '../models/weekly_checkin.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _db;
  String? _activeUserId;

  static const String _webStorageKey = 'maxxi_web_workouts';
  static const String _webCheckInsStorageKey = 'maxxi_web_checkins';

  /// Active user scope used for local SQLite & SharedPreferences partitioning.
  String get activeUserId =>
      (_activeUserId != null && _activeUserId!.isNotEmpty)
          ? _activeUserId!
          : 'guest';

  Future<void> setActiveUserId(String? userId) async {
    final normalized =
        (userId != null && userId.trim().isNotEmpty) ? userId.trim() : 'guest';
    _activeUserId = normalized;
    final prefs = await SharedPreferences.getInstance();
    if (normalized == 'guest') {
      await prefs.remove(AppConstants.keyActiveUserId);
    } else {
      await prefs.setString(AppConstants.keyActiveUserId, normalized);
    }
  }

  Future<String> _resolveUserId() async {
    if (_activeUserId != null && _activeUserId!.isNotEmpty) {
      return _activeUserId!;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(AppConstants.keyActiveUserId);
    _activeUserId =
        (saved != null && saved.trim().isNotEmpty) ? saved.trim() : 'guest';
    return _activeUserId!;
  }

  String _scopedWorkoutsPrefKey(String userId) =>
      AppConstants.scopedUserKey(_webStorageKey, userId);

  String _scopedCheckInsPrefKey(String userId) =>
      AppConstants.scopedUserKey(_webCheckInsStorageKey, userId);

  /// Initializes database storage safely on both Native (SQLite) and Web (SharedPreferences).
  Future<void> init() async {
    await _resolveUserId();
    if (kIsWeb) {
      await SharedPreferences.getInstance();
      return;
    }
    try {
      _db = await _initDatabase();
    } catch (e) {
      if (kDebugMode) {
        print('DatabaseService: SQLite init bypassed or failed: $e');
      }
    }
  }

  /// SQLite Database instance for mobile. Returns null on Web.
  Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_db != null) return _db!;
    try {
      _db = await _initDatabase();
    } catch (_) {
      return null;
    }
    return _db;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'maxxi_workouts.db');

    return await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE workouts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL DEFAULT 'guest',
            category TEXT NOT NULL,
            date_string TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            notes TEXT
          )
        ''');
        await db.execute('''
          CREATE INDEX idx_workouts_user_date ON workouts (user_id, date_string)
        ''');
        await _createWeeklyCheckInsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createWeeklyCheckInsTable(db);
        }
        if (oldVersion < 3) {
          // Clear legacy pre-auth unscoped rows so they never leak to authenticated users.
          await db.delete('workouts');
          await db.delete('weekly_checkins');
          await db.execute(
            "ALTER TABLE workouts ADD COLUMN user_id TEXT NOT NULL DEFAULT 'guest'",
          );
          await db.execute(
            "ALTER TABLE weekly_checkins ADD COLUMN user_id TEXT NOT NULL DEFAULT 'guest'",
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_workouts_user_date ON workouts (user_id, date_string)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_checkins_user_date ON weekly_checkins (user_id, date_string)',
          );
        }
      },
    );
  }

  Future<void> _createWeeklyCheckInsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weekly_checkins (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL DEFAULT 'guest',
        date_string TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        weight_value REAL NOT NULL,
        weight_unit TEXT NOT NULL,
        weight_source TEXT NOT NULL,
        body_photo_path TEXT NOT NULL,
        scale_photo_path TEXT,
        notes TEXT,
        streak_at_checkin INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_checkins_user_date ON weekly_checkins (user_id, date_string)
    ''');
  }

  /// Enforces strictly one workout completion per user per day (`date_string`).
  Future<int> insertWorkout(WorkoutEntry entry) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedWorkoutsPrefKey(userId);
      final list = prefs.getStringList(key) ?? [];
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        if (map['date_string'] == entry.dateString) {
          return (map['id'] as int?) ?? 1;
        }
      }
      final id = DateTime.now().millisecondsSinceEpoch;
      final entryWithId = WorkoutEntry(
        id: id,
        category: entry.category,
        dateString: entry.dateString,
        timestamp: entry.timestamp,
        notes: entry.notes,
      );
      list.add(jsonEncode(entryWithId.toMap()));
      await prefs.setStringList(key, list);
      return id;
    }

    final db = await database;
    if (db != null) {
      final existing = await db.query(
        'workouts',
        columns: ['id'],
        where: 'user_id = ? AND date_string = ?',
        whereArgs: [userId, entry.dateString],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return (existing.first['id'] as int?) ?? 1;
      }
      final map = Map<String, dynamic>.from(entry.toMap());
      map['user_id'] = userId;
      return await db.insert('workouts', map);
    }
    return 0;
  }

  Future<bool> hasWorkoutOnDate(String dateString) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        if (map['date_string'] == dateString) {
          return true;
        }
      }
      return false;
    }

    final db = await database;
    if (db != null) {
      final res = await db.query(
        'workouts',
        where: 'user_id = ? AND date_string = ?',
        whereArgs: [userId, dateString],
        limit: 1,
      );
      return res.isNotEmpty;
    }
    return false;
  }

  Future<List<WorkoutEntry>> getWorkoutsForDate(String dateString) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      final entries = <WorkoutEntry>[];
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        if (map['date_string'] == dateString) {
          entries.add(WorkoutEntry.fromMap(map));
        }
      }
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return entries;
    }

    final db = await database;
    if (db != null) {
      final res = await db.query(
        'workouts',
        where: 'user_id = ? AND date_string = ?',
        whereArgs: [userId, dateString],
        orderBy: 'timestamp DESC',
      );
      return res.map((m) => WorkoutEntry.fromMap(m)).toList();
    }
    return [];
  }

  Future<Set<String>> getCompletedDates() async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      final set = <String>{};
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        final date = map['date_string'] as String?;
        if (date != null) set.add(date);
      }
      return set;
    }

    final db = await database;
    if (db != null) {
      final res = await db.rawQuery(
        'SELECT DISTINCT date_string FROM workouts WHERE user_id = ?',
        [userId],
      );
      return res.map((r) => r['date_string'] as String).toSet();
    }
    return {};
  }

  Future<int> getTotalWorkoutsCount() async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      return list.length;
    }

    final db = await database;
    if (db != null) {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as count FROM workouts WHERE user_id = ?',
        [userId],
      );
      return Sqflite.firstIntValue(res) ?? 0;
    }
    return 0;
  }

  Future<List<WorkoutEntry>> getAllWorkouts({int limit = 100}) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      final entries = <WorkoutEntry>[];
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        entries.add(WorkoutEntry.fromMap(map));
      }
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return entries.take(limit).toList();
    }

    final db = await database;
    if (db != null) {
      final res = await db.query(
        'workouts',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
        limit: limit,
      );
      return res.map((m) => WorkoutEntry.fromMap(m)).toList();
    }
    return [];
  }

  Future<String?> getEarliestWorkoutDate() async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedWorkoutsPrefKey(userId)) ?? [];
      if (list.isEmpty) return null;
      String? earliest;
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        final date = map['date_string'] as String?;
        if (date != null && (earliest == null || date.compareTo(earliest) < 0)) {
          earliest = date;
        }
      }
      return earliest;
    }

    final db = await database;
    if (db != null) {
      final res = await db.rawQuery(
        'SELECT MIN(date_string) as earliest_date FROM workouts WHERE user_id = ?',
        [userId],
      );
      if (res.isNotEmpty) {
        return res.first['earliest_date'] as String?;
      }
    }
    return null;
  }

  Future<int> insertWeeklyCheckIn(WeeklyCheckIn checkIn) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedCheckInsPrefKey(userId);
      final list = prefs.getStringList(key) ?? [];
      final id = DateTime.now().millisecondsSinceEpoch;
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
      list.add(jsonEncode(saved.toMap()));
      await prefs.setStringList(key, list);
      return id;
    }

    final db = await database;
    if (db != null) {
      final map = Map<String, dynamic>.from(checkIn.toMap());
      map['user_id'] = userId;
      return await db.insert('weekly_checkins', map);
    }
    return 0;
  }

  Future<List<WeeklyCheckIn>> getAllWeeklyCheckIns({int limit = 50}) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_scopedCheckInsPrefKey(userId)) ?? [];
      final items = <WeeklyCheckIn>[];
      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        items.add(WeeklyCheckIn.fromMap(map));
      }
      items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return items.take(limit).toList();
    }

    final db = await database;
    if (db != null) {
      final res = await db.query(
        'weekly_checkins',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
        limit: limit,
      );
      return res.map((m) => WeeklyCheckIn.fromMap(m)).toList();
    }
    return [];
  }

  Future<WeeklyCheckIn?> getLatestWeeklyCheckIn() async {
    final list = await getAllWeeklyCheckIns(limit: 1);
    return list.isNotEmpty ? list.first : null;
  }

  /// Replaces local workout history cache strictly for the active user.
  Future<void> replaceAllWorkouts(List<WorkoutEntry> entries) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final encoded = entries.map((e) => jsonEncode(e.toMap())).toList();
      await prefs.setStringList(_scopedWorkoutsPrefKey(userId), encoded);
      return;
    }

    final db = await database;
    if (db != null) {
      await db.transaction((txn) async {
        await txn.delete('workouts', where: 'user_id = ?', whereArgs: [userId]);
        for (final entry in entries) {
          final map = Map<String, dynamic>.from(entry.toMap());
          map.remove('id');
          map['user_id'] = userId;
          await txn.insert('workouts', map);
        }
      });
    }
  }

  /// Replaces local check-in cache strictly for the active user.
  Future<void> replaceAllWeeklyCheckIns(List<WeeklyCheckIn> checkIns) async {
    final userId = await _resolveUserId();

    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final encoded = checkIns.map((e) => jsonEncode(e.toMap())).toList();
      await prefs.setStringList(_scopedCheckInsPrefKey(userId), encoded);
      return;
    }

    final db = await database;
    if (db != null) {
      await db.transaction((txn) async {
        await txn.delete(
          'weekly_checkins',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        for (final checkIn in checkIns) {
          final map = Map<String, dynamic>.from(checkIn.toMap());
          map.remove('id');
          map['user_id'] = userId;
          await txn.insert('weekly_checkins', map);
        }
      });
    }
  }

  /// Clears all local workouts and check-ins on logout or account switch.
  Future<void> clearAllUserData({String? targetUserId}) async {
    final prefs = await SharedPreferences.getInstance();
    final uid = targetUserId ?? await _resolveUserId();

    await prefs.remove(_webStorageKey);
    await prefs.remove(_webCheckInsStorageKey);
    await prefs.remove(_scopedWorkoutsPrefKey(uid));
    await prefs.remove(_scopedCheckInsPrefKey(uid));
    await prefs.remove(_scopedWorkoutsPrefKey('guest'));
    await prefs.remove(_scopedCheckInsPrefKey('guest'));

    if (!kIsWeb && _db != null) {
      final db = await database;
      if (db != null) {
        await db.delete('workouts');
        await db.delete('weekly_checkins');
      }
    }
  }
}
