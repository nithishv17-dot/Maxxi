import 'dart:math' as math;
import 'weekly_checkin.dart';

class ExerciseSetEntry {
  final double weight;
  final int reps;
  final bool hasExplicitReps;

  const ExerciseSetEntry({
    required this.weight,
    this.reps = 1,
    this.hasExplicitReps = false,
  });

  double get volume => weight * math.max(1, reps);

  static String formatNumber(double val) {
    if (val == val.roundToDouble()) {
      return val.toInt().toString();
    }
    return val
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String toToken() {
    final wStr = formatNumber(weight);
    if (hasExplicitReps && reps > 0) {
      return '${wStr}x$reps';
    }
    return wStr;
  }

  String formatDisplay() {
    final wStr = formatNumber(weight);
    if (hasExplicitReps && reps > 0) {
      return '${wStr}kg × $reps';
    }
    return '$wStr kg';
  }

  static ExerciseSetEntry? tryParse(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return null;

    final sepMatch = RegExp(r'^([0-9]+(?:\.[0-9]+)?)\s*[x×]\s*([0-9]+)$')
        .firstMatch(trimmed);
    if (sepMatch != null) {
      final w = double.tryParse(sepMatch.group(1)!);
      final r = int.tryParse(sepMatch.group(2)!);
      if (w == null || w <= 0 || r == null || r <= 0) return null;
      return ExerciseSetEntry(weight: w, reps: r, hasExplicitReps: true);
    }

    final wOnly = double.tryParse(trimmed);
    if (wOnly == null || wOnly <= 0) return null;
    return ExerciseSetEntry(weight: wOnly, reps: 1, hasExplicitReps: false);
  }

  static List<ExerciseSetEntry> parseList(Iterable<dynamic> rawItems) {
    final list = <ExerciseSetEntry>[];
    for (final item in rawItems) {
      final parsed = tryParse(item.toString());
      if (parsed != null) {
        list.add(parsed);
      }
    }
    return list;
  }

  static double calculateVolume(List<ExerciseSetEntry> sets) {
    return sets.fold<double>(0.0, (sum, s) => sum + s.volume);
  }

  static double maxWeight(List<ExerciseSetEntry> sets) {
    return sets.fold<double>(0.0, (prev, s) => math.max(prev, s.weight));
  }
}

class ExerciseSessionRecord {
  final String exerciseId;
  final String categoryId;
  final String dateString; // YYYY-MM-DD
  final DateTime timestamp;
  final List<ExerciseSetEntry> sets;

  const ExerciseSessionRecord({
    required this.exerciseId,
    required this.categoryId,
    required this.dateString,
    required this.timestamp,
    required this.sets,
  });

  double get topWeight => ExerciseSetEntry.maxWeight(sets);

  double get totalVolume => ExerciseSetEntry.calculateVolume(sets);

  ExerciseSetEntry? get topSet {
    if (sets.isEmpty) return null;
    var best = sets.first;
    for (final s in sets.skip(1)) {
      if (s.weight > best.weight ||
          (s.weight == best.weight && s.reps > best.reps)) {
        best = s;
      }
    }
    return best;
  }

  String get summaryLabel {
    if (sets.isEmpty) return '';
    final top = topSet!;
    final volStr = ExerciseSetEntry.formatNumber(totalVolume);
    return '${sets.length} set${sets.length == 1 ? '' : 's'} • Top ${top.formatDisplay()} • Vol $volStr kg';
  }

  Map<String, dynamic> toMap() {
    return {
      'exerciseId': exerciseId,
      'categoryId': categoryId,
      'dateString': dateString,
      'timestamp': timestamp.toIso8601String(),
      'sets': sets.map((s) => s.toToken()).toList(),
    };
  }

  factory ExerciseSessionRecord.fromMap(Map<String, dynamic> map) {
    final rawSets = map['sets'] as List<dynamic>? ?? const [];
    final parsedTimestamp =
        DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now();
    final dateStr = (map['dateString'] ?? map['date_string'] ?? '').toString();
    return ExerciseSessionRecord(
      exerciseId: (map['exerciseId'] ?? '').toString(),
      categoryId: (map['categoryId'] ?? '').toString(),
      dateString: dateStr.isNotEmpty
          ? dateStr
          : '${parsedTimestamp.year.toString().padLeft(4, '0')}-${parsedTimestamp.month.toString().padLeft(2, '0')}-${parsedTimestamp.day.toString().padLeft(2, '0')}',
      timestamp: parsedTimestamp,
      sets: ExerciseSetEntry.parseList(rawSets),
    );
  }
}

class PlottedPoint {
  final int weekIndex; // 0..7 -> W1..W8
  final String weekLabel;
  final double value;
  final DateTime date;
  final String? detail;

  const PlottedPoint({
    required this.weekIndex,
    required this.weekLabel,
    required this.value,
    required this.date,
    this.detail,
  });
}

class ExerciseRecordsSummary {
  final double? prWeight;
  final DateTime? prDate;
  final double? prVolume;
  final ExerciseSessionRecord? previousSession;

  const ExerciseRecordsSummary({
    this.prWeight,
    this.prDate,
    this.prVolume,
    this.previousSession,
  });
}

class WorkoutAnalyticsHelper {
  static const List<String> weekLabels = [
    'W1',
    'W2',
    'W3',
    'W4',
    'W5',
    'W6',
    'W7',
    'W8',
  ];

  /// Returns Monday 00:00:00 of the calendar week containing [dt].
  static DateTime startOfCalendarWeek(DateTime dt) {
    final dayOnly = DateTime(dt.year, dt.month, dt.day);
    return dayOnly.subtract(Duration(days: dayOnly.weekday - 1));
  }

  static DateTime _resolveWindowStartMonday(
    DateTime earliest,
    DateTime latest,
  ) {
    final earliestMonday = startOfCalendarWeek(earliest);
    final latestMonday = startOfCalendarWeek(latest);
    final spanWeeks = latestMonday.difference(earliestMonday).inDays ~/ 7;
    if (spanWeeks <= 7) {
      return earliestMonday;
    }
    return latestMonday.subtract(const Duration(days: 49));
  }

  /// Groups exercise sessions by real date first (avoiding multi-set fake week expansion),
  /// then maps each real calendar week into `W1`–`W8` with the point's own entry date.
  static List<PlottedPoint> bucketSessionsByWeek({
    required List<ExerciseSessionRecord> sessions,
    bool useVolume = false,
  }) {
    final valid = sessions.where((s) => s.sets.isNotEmpty).toList();
    if (valid.isEmpty) return const [];

    // Aggregate per calendar date (latest saved state for a day represents that day's session)
    final byDate = <String, ExerciseSessionRecord>{};
    for (final s in valid) {
      final existing = byDate[s.dateString];
      if (existing == null || s.timestamp.isAfter(existing.timestamp)) {
        byDate[s.dateString] = s;
      }
    }

    final sorted = byDate.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final windowStart =
        _resolveWindowStartMonday(sorted.first.timestamp, sorted.last.timestamp);

    final byWeek = <int, List<ExerciseSessionRecord>>{};
    for (final s in sorted) {
      final weekIdx =
          startOfCalendarWeek(s.timestamp).difference(windowStart).inDays ~/ 7;
      if (weekIdx >= 0 && weekIdx < 8) {
        byWeek.putIfAbsent(weekIdx, () => []).add(s);
      }
    }

    final result = <PlottedPoint>[];
    final weekKeys = byWeek.keys.toList()..sort();
    for (final weekIdx in weekKeys) {
      final weekSessions = byWeek[weekIdx]!;
      if (useVolume) {
        final totalWeekVol = weekSessions.fold<double>(
          0.0,
          (sum, s) => sum + s.totalVolume,
        );
        final latestInWeek = weekSessions.reduce(
          (a, b) => a.timestamp.isAfter(b.timestamp) ? a : b,
        );
        result.add(
          PlottedPoint(
            weekIndex: weekIdx,
            weekLabel: weekLabels[weekIdx],
            value: totalWeekVol,
            date: latestInWeek.timestamp,
            detail:
                '${weekSessions.length} session${weekSessions.length == 1 ? '' : 's'}',
          ),
        );
      } else {
        var best = weekSessions.first;
        for (final s in weekSessions.skip(1)) {
          if (s.topWeight > best.topWeight ||
              (s.topWeight == best.topWeight &&
                  s.timestamp.isAfter(best.timestamp))) {
            best = s;
          }
        }
        result.add(
          PlottedPoint(
            weekIndex: weekIdx,
            weekLabel: weekLabels[weekIdx],
            value: best.topWeight,
            date: best.timestamp,
            detail: best.topSet?.formatDisplay(),
          ),
        );
      }
    }
    return result;
  }

  /// Groups bodyweight check-ins by real calendar date and maps them onto `W1`–`W8`
  /// preserving each check-in's own actual date.
  static List<PlottedPoint> bucketCheckInsByWeek(
    List<WeeklyCheckIn> checkIns,
  ) {
    if (checkIns.isEmpty) return const [];

    final byDate = <String, WeeklyCheckIn>{};
    for (final c in checkIns) {
      final existing = byDate[c.dateString];
      if (existing == null || c.timestamp.isAfter(existing.timestamp)) {
        byDate[c.dateString] = c;
      }
    }

    final sorted = byDate.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final windowStart =
        _resolveWindowStartMonday(sorted.first.timestamp, sorted.last.timestamp);

    final byWeek = <int, WeeklyCheckIn>{};
    for (final c in sorted) {
      final weekIdx =
          startOfCalendarWeek(c.timestamp).difference(windowStart).inDays ~/ 7;
      if (weekIdx >= 0 && weekIdx < 8) {
        final existing = byWeek[weekIdx];
        if (existing == null || c.timestamp.isAfter(existing.timestamp)) {
          byWeek[weekIdx] = c;
        }
      }
    }

    final keys = byWeek.keys.toList()..sort();
    return keys
        .map(
          (weekIdx) => PlottedPoint(
            weekIndex: weekIdx,
            weekLabel: weekLabels[weekIdx],
            value: byWeek[weekIdx]!.weightInKg,
            date: byWeek[weekIdx]!.timestamp,
            detail: byWeek[weekIdx]!.formattedWeight,
          ),
        )
        .toList();
  }

  /// Computes PR weight/volume and the most recent prior session benchmark before [currentDateString].
  static ExerciseRecordsSummary summarizeExerciseRecords(
    List<ExerciseSessionRecord> sessions, {
    String? currentDateString,
  }) {
    final valid = sessions.where((s) => s.sets.isNotEmpty).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    if (valid.isEmpty) {
      return const ExerciseRecordsSummary();
    }

    double bestWeight = 0;
    DateTime? bestWeightDate;
    double bestVolume = 0;

    for (final s in valid) {
      if (s.topWeight > bestWeight) {
        bestWeight = s.topWeight;
        bestWeightDate = s.timestamp;
      }
      if (s.totalVolume > bestVolume) {
        bestVolume = s.totalVolume;
      }
    }

    ExerciseSessionRecord? prev;
    if (currentDateString != null) {
      final prior = valid.where((s) => s.dateString != currentDateString).toList();
      if (prior.isNotEmpty) {
        prev = prior.last;
      }
    } else if (valid.length >= 2) {
      prev = valid[valid.length - 2];
    }

    return ExerciseRecordsSummary(
      prWeight: bestWeight > 0 ? bestWeight : null,
      prDate: bestWeightDate,
      prVolume: bestVolume > 0 ? bestVolume : null,
      previousSession: prev,
    );
  }
}
