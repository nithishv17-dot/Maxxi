/// Data model for a completed 7th-day physique & weight check-in.
class WeeklyCheckIn {
  final int? id;
  final String dateString; // YYYY-MM-DD
  final DateTime timestamp;
  final double weightValue;
  final String weightUnit; // 'kg' or 'lbs'
  final String weightSource; // 'manual', 'photo_ocr', 'photo_ocr_edited'
  final String bodyPhotoPath; // Required captured body photo
  final String? scalePhotoPath; // Optional scale photo used for OCR
  final String? notes;
  final int streakAtCheckIn;

  const WeeklyCheckIn({
    this.id,
    required this.dateString,
    required this.timestamp,
    required this.weightValue,
    this.weightUnit = 'kg',
    required this.weightSource,
    required this.bodyPhotoPath,
    this.scalePhotoPath,
    this.notes,
    this.streakAtCheckIn = 0,
  });

  double get weightInKg =>
      weightUnit == 'lbs' ? weightValue * 0.45359237 : weightValue;

  String get formattedWeight =>
      '${weightValue.toStringAsFixed(1)} $weightUnit';

  String get weightSourceLabel {
    switch (weightSource) {
      case 'photo_ocr':
        return 'Photo OCR';
      case 'photo_ocr_edited':
        return 'Photo OCR (Edited)';
      case 'manual':
      default:
        return 'Manual Entry';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'date_string': dateString,
      'timestamp': timestamp.toIso8601String(),
      'weight_value': weightValue,
      'weight_unit': weightUnit,
      'weight_source': weightSource,
      'body_photo_path': bodyPhotoPath,
      'scale_photo_path': scalePhotoPath,
      'notes': notes,
      'streak_at_checkin': streakAtCheckIn,
    };
  }

  factory WeeklyCheckIn.fromMap(Map<String, dynamic> map) {
    return WeeklyCheckIn(
      id: map['id'] as int?,
      dateString: map['date_string'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      weightValue: (map['weight_value'] as num).toDouble(),
      weightUnit: (map['weight_unit'] as String?) ?? 'kg',
      weightSource: (map['weight_source'] as String?) ?? 'manual',
      bodyPhotoPath: map['body_photo_path'] as String,
      scalePhotoPath: map['scale_photo_path'] as String?,
      notes: map['notes'] as String?,
      streakAtCheckIn: (map['streak_at_checkin'] as int?) ?? 0,
    );
  }
}

/// Pure, unit-testable helper for evaluating the 7th-day check-in cycle.
class WeeklyCheckInSchedule {
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Returns whether the weekly check-in is currently due.
  ///
  /// - After at least one check-in: due when >= 7 days have elapsed since `lastCheckInDate`.
  /// - Before the first check-in: due on the 7th day of the cycle (`>= 6` days after `cycleStartDate`,
  ///   or when `currentStreak >= 7`).
  static bool isDue({
    required DateTime now,
    String? lastCheckInDateStr,
    String? cycleStartDateStr,
    int currentStreak = 0,
  }) {
    final today = dateOnly(now);

    if (lastCheckInDateStr != null && lastCheckInDateStr.isNotEmpty) {
      final last = DateTime.tryParse(lastCheckInDateStr);
      if (last != null) {
        final daysSince = today.difference(dateOnly(last)).inDays;
        return daysSince >= 7;
      }
    }

    if (currentStreak >= 7) {
      return true;
    }

    if (cycleStartDateStr != null && cycleStartDateStr.isNotEmpty) {
      final start = DateTime.tryParse(cycleStartDateStr);
      if (start != null) {
        final daysElapsed = today.difference(dateOnly(start)).inDays;
        return daysElapsed >= 6;
      }
    }

    return false;
  }

  /// Returns days remaining until the next check-in is due (0 if due now).
  static int daysRemaining({
    required DateTime now,
    String? lastCheckInDateStr,
    String? cycleStartDateStr,
    int currentStreak = 0,
  }) {
    if (isDue(
      now: now,
      lastCheckInDateStr: lastCheckInDateStr,
      cycleStartDateStr: cycleStartDateStr,
      currentStreak: currentStreak,
    )) {
      return 0;
    }

    final today = dateOnly(now);

    if (lastCheckInDateStr != null && lastCheckInDateStr.isNotEmpty) {
      final last = DateTime.tryParse(lastCheckInDateStr);
      if (last != null) {
        final diff = today.difference(dateOnly(last)).inDays;
        return (7 - diff).clamp(0, 7);
      }
    }

    if (cycleStartDateStr != null && cycleStartDateStr.isNotEmpty) {
      final start = DateTime.tryParse(cycleStartDateStr);
      if (start != null) {
        final diff = today.difference(dateOnly(start)).inDays;
        return (6 - diff).clamp(0, 7);
      }
    }

    return 6;
  }

  /// Returns current day number within the 7-day cycle (1..7+).
  static int cycleDayNumber({
    required DateTime now,
    String? lastCheckInDateStr,
    String? cycleStartDateStr,
  }) {
    final today = dateOnly(now);

    if (lastCheckInDateStr != null && lastCheckInDateStr.isNotEmpty) {
      final last = DateTime.tryParse(lastCheckInDateStr);
      if (last != null) {
        return (today.difference(dateOnly(last)).inDays).clamp(0, 999);
      }
    }

    if (cycleStartDateStr != null && cycleStartDateStr.isNotEmpty) {
      final start = DateTime.tryParse(cycleStartDateStr);
      if (start != null) {
        return (today.difference(dateOnly(start)).inDays + 1).clamp(1, 999);
      }
    }

    return 1;
  }
}
