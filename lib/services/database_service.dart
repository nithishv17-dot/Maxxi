import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/workout_entry.dart';
import '../models/weekly_checkin.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _db;
  static const String _webStorageKey = 'reprage_web_workouts';
  static const String _webCheckInsStorageKey = 'reprage_web_checkins';

  /// Initializes database storage safely on both Native (SQLite) and Web (SharedPreferences)
  Future<void> init() async {
    if (kIsWeb) {
      // SharedPreferences is used for web storage fallback
      await SharedPreferences.getInstance();
      return;
    }
    try {
      _db = await _initDatabase();
    } catch (e) {
      // Graceful fallback for environments (e.g. headless unit tests) where sqflite native factory is not bound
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
    final path = p.join(dbPath, 'reprage_workouts.db');

    return await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE workouts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category TEXT NOT NULL,
            date_string TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            notes TEXT
          )
        ''');
        await db.execute('''
          CREATE INDEX idx_workouts_date ON workouts (date_string)
        ''');
        await _createWeeklyCheckInsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createWeeklyCheckInsTable(db);
        }
      },
    );
  }

  Future<void> _createWeeklyCheckInsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weekly_checkins (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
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
      CREATE INDEX IF NOT EXISTS idx_checkins_date ON weekly_checkins (date_string)
    ''');
  }

  /// Enforces strictly one workout completion per day (`date_string`).
  Future<int> insertWorkout(WorkoutEntry entry) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
      await prefs.setStringList(_webStorageKey, list);
      return id;
    }

    final db = await database;
    if (db != null) {
      final existing = await db.query(
        'workouts',
        columns: ['id'],
        where: 'date_string = ?',
        whereArgs: [entry.dateString],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return (existing.first['id'] as int?) ?? 1;
      }
      return await db.insert('workouts', entry.toMap());
    }
    return 0;
  }

  Future<bool> hasWorkoutOnDate(String dateString) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
        where: 'date_string = ?',
        whereArgs: [dateString],
        limit: 1,
      );
      return res.isNotEmpty;
    }
    return false;
  }

  Future<List<WorkoutEntry>> getWorkoutsForDate(String dateString) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
        where: 'date_string = ?',
        whereArgs: [dateString],
        orderBy: 'timestamp DESC',
      );
      return res.map((m) => WorkoutEntry.fromMap(m)).toList();
    }
    return [];
  }

  Future<Set<String>> getCompletedDates() async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
      final res = await db.rawQuery('SELECT DISTINCT date_string FROM workouts');
      return res.map((r) => r['date_string'] as String).toSet();
    }
    return {};
  }

  Future<int> getTotalWorkoutsCount() async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
      return list.length;
    }

    final db = await database;
    if (db != null) {
      final res = await db.rawQuery('SELECT COUNT(*) as count FROM workouts');
      return Sqflite.firstIntValue(res) ?? 0;
    }
    return 0;
  }

  Future<List<WorkoutEntry>> getAllWorkouts({int limit = 100}) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
        orderBy: 'timestamp DESC',
        limit: limit,
      );
      return res.map((m) => WorkoutEntry.fromMap(m)).toList();
    }
    return [];
  }

  Future<String?> getEarliestWorkoutDate() async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webStorageKey) ?? [];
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
        'SELECT MIN(date_string) as earliest_date FROM workouts',
      );
      if (res.isNotEmpty) {
        return res.first['earliest_date'] as String?;
      }
    }
    return null;
  }

  Future<int> insertWeeklyCheckIn(WeeklyCheckIn checkIn) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webCheckInsStorageKey) ?? [];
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
      await prefs.setStringList(_webCheckInsStorageKey, list);
      return id;
    }

    final db = await database;
    if (db != null) {
      return await db.insert('weekly_checkins', checkIn.toMap());
    }
    return 0;
  }

  Future<List<WeeklyCheckIn>> getAllWeeklyCheckIns({int limit = 50}) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_webCheckInsStorageKey) ?? [];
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

  /// Replaces local workout history cache with the signed-in user's cloud records.
  Future<void> replaceAllWorkouts(List<WorkoutEntry> entries) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final encoded = entries.map((e) => jsonEncode(e.toMap())).toList();
      await prefs.setStringList(_webStorageKey, encoded);
      return;
    }

    final db = await database;
    if (db != null) {
      await db.transaction((txn) async {
        await txn.delete('workouts');
        for (final entry in entries) {
          final map = Map<String, dynamic>.from(entry.toMap());
          map.remove('id');
          await txn.insert('workouts', map);
        }
      });
    }
  }

  /// Replaces local check-in cache with the signed-in user's cloud records.
  Future<void> replaceAllWeeklyCheckIns(List<WeeklyCheckIn> checkIns) async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final encoded = checkIns.map((e) => jsonEncode(e.toMap())).toList();
      await prefs.setStringList(_webCheckInsStorageKey, encoded);
      return;
    }

    final db = await database;
    if (db != null) {
      await db.transaction((txn) async {
        await txn.delete('weekly_checkins');
        for (final checkIn in checkIns) {
          final map = Map<String, dynamic>.from(checkIn.toMap());
          map.remove('id');
          await txn.insert('weekly_checkins', map);
        }
      });
    }
  }

  /// Clears all user-scoped workouts and weekly check-ins on logout or user switch.
  Future<void> clearAllUserData() async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_webStorageKey);
      await prefs.remove(_webCheckInsStorageKey);
    } else {
      final db = await database;
      if (db != null) {
        await db.delete('workouts');
        await db.delete('weekly_checkins');
      }
    }
  }
}
