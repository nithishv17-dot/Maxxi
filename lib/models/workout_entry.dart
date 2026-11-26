import '../core/constants/app_constants.dart';

class WorkoutEntry {
  final int? id;
  final WorkoutCategory category;
  final String dateString; // YYYY-MM-DD
  final DateTime timestamp;
  final String? notes;

  WorkoutEntry({
    this.id,
    required this.category,
    required this.dateString,
    required this.timestamp,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category': category.id,
      'date_string': dateString,
      'timestamp': timestamp.toIso8601String(),
      'notes': notes,
    };
  }

  factory WorkoutEntry.fromMap(Map<String, dynamic> map) {
    return WorkoutEntry(
      id: map['id'] as int?,
      category: WorkoutCategoryExtension.fromId(map['category'] as String),
      dateString: map['date_string'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      notes: map['notes'] as String?,
    );
  }
}
