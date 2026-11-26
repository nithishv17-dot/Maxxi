import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/workout_entry.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'reprage_workouts.db');

    return await openDatabase(
      path,
      version: 1,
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
      },
    );
  }

  Future<int> insertWorkout(WorkoutEntry entry) async {
    final db = await database;
    return await db.insert('workouts', entry.toMap());
  }

  Future<bool> hasWorkoutOnDate(String dateString) async {
    final db = await database;
    final res = await db.query(
      'workouts',
      where: 'date_string = ?',
      whereArgs: [dateString],
      limit: 1,
    );
    return res.isNotEmpty;
  }

  Future<List<WorkoutEntry>> getWorkoutsForDate(String dateString) async {
    final db = await database;
    final res = await db.query(
      'workouts',
      where: 'date_string = ?',
      whereArgs: [dateString],
      orderBy: 'timestamp DESC',
    );
    return res.map((m) => WorkoutEntry.fromMap(m)).toList();
  }

  Future<Set<String>> getCompletedDates() async {
    final db = await database;
    final res = await db.rawQuery('SELECT DISTINCT date_string FROM workouts');
    return res.map((r) => r['date_string'] as String).toSet();
  }

  Future<int> getTotalWorkoutsCount() async {
    final db = await database;
    final res = await db.rawQuery('SELECT COUNT(*) as count FROM workouts');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<List<WorkoutEntry>> getAllWorkouts({int limit = 100}) async {
    final db = await database;
    final res = await db.query(
      'workouts',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return res.map((m) => WorkoutEntry.fromMap(m)).toList();
  }
}
