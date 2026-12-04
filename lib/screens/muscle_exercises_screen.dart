import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/exercise_log.dart';
import '../services/cloud_sync_service.dart';
import '../services/database_service.dart';
import '../services/streak_service.dart';

class _ExerciseItem {
  final String id;
  final String name;
  final String meta;
  final IconData icon;

  const _ExerciseItem({
    required this.id,
    required this.name,
    required this.meta,
    required this.icon,
  });
}

class _MuscleGroup {
  final String name;
  final IconData icon;
  final Color accentColor;
  final List<_ExerciseItem> exercises;

  const _MuscleGroup({
    required this.name,
    required this.icon,
    required this.accentColor,
    required this.exercises,
  });
}

class MuscleExercisesScreen extends StatefulWidget {
  final WorkoutCategory category;

  const MuscleExercisesScreen({
    super.key,
    required this.category,
  });

  @override
  State<MuscleExercisesScreen> createState() => _MuscleExercisesScreenState();
}

class _MuscleExercisesScreenState extends State<MuscleExercisesScreen> {
  // Exact dark design tokens matching the Maxxi Muscle Exercises & Set Logger design
  static const Color _bgSurface = Color(0xFF10141A);
  static const Color _bgContainerLowest = Color(0xFF0A0E14);
  static const Color _bgContainerLow = Color(0xFF181C22);
  static const Color _bgContainer = Color(0xFF1C2026);
  static const Color _bgContainerHigh = Color(0xFF262A31);
  static const Color _outlineVariant = Color(0xFF2D3137);
  static const Color _onSurface = Color(0xFFDFE2EB);
  static const Color _onSurfaceVariant = Color(0xFFA8ABB3);
  static const Color _brandOrange = Color(0xFFF97316);
  static const Color _brandEmerald = Color(0xFF10B981);
  static const Color _brandBlue = Color(0xFF3B82F6);
  static const Color _brandCrimson = Color(0xFFEF4444);
  static const Color _darkError = Color(0xFFFFB4AB);

  late final List<_MuscleGroup> _muscles;
  late final Set<int> _expandedIndices;
  Map<String, List<String>> _loggedSets = {};
  Map<String, String> _loggedSetDates = {};
  Map<String, List<ExerciseSessionRecord>> _exerciseHistory = {};
  bool _isSavingWorkout = false;

  String get _storageKey => AppConstants.scopedUserKey(
        'maxxi_logged_sets_${widget.category.id}',
        DatabaseService().activeUserId,
      );

  String get _datesStorageKey => AppConstants.scopedUserKey(
        'maxxi_logged_set_dates_${widget.category.id}',
        DatabaseService().activeUserId,
      );

  String get _historyStorageKey => AppConstants.scopedUserKey(
        'maxxi_exercise_history',
        DatabaseService().activeUserId,
      );

  @override
  void initState() {
    super.initState();
    _muscles = _buildMuscleGroups(widget.category);
    _expandedIndices = {0};
    _loadPersistedSets();
  }

  List<_MuscleGroup> _buildMuscleGroups(WorkoutCategory category) {
    switch (category) {
      case WorkoutCategory.chestTriceps:
        return const [
          _MuscleGroup(
            name: 'Chest',
            icon: Icons.fitness_center_rounded,
            accentColor: _brandOrange,
            exercises: [
              _ExerciseItem(
                id: 'flat-press',
                name: 'Flat press',
                meta: 'Mid Chest • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'incline-press',
                name: 'Incline press',
                meta: 'Upper Chest • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'lower-chest',
                name: 'Lower chest',
                meta: 'Lower Pecs • 3 Sets',
                icon: Icons.height_rounded,
              ),
              _ExerciseItem(
                id: 'chest-flys',
                name: 'Chest flys',
                meta: 'Inner Chest • 3 Sets',
                icon: Icons.sync_alt_rounded,
              ),
            ],
          ),
          _MuscleGroup(
            name: 'Triceps',
            icon: Icons.bolt_rounded,
            accentColor: _brandOrange,
            exercises: [
              _ExerciseItem(
                id: 'pushdowns',
                name: 'Pushdowns',
                meta: 'Lateral Head • 3 Sets',
                icon: Icons.arrow_downward_rounded,
              ),
              _ExerciseItem(
                id: 'kickbacks',
                name: 'Kickbacks',
                meta: 'Tricep Isolation • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'overhead-extension',
                name: 'Overhead extension',
                meta: 'Long Head • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'tricep-dips',
                name: 'Dips',
                meta: 'Compound Push • 3 Sets',
                icon: Icons.height_rounded,
              ),
            ],
          ),
        ];

      case WorkoutCategory.backBiceps:
        return const [
          _MuscleGroup(
            name: 'Back',
            icon: Icons.accessibility_new_rounded,
            accentColor: _brandBlue,
            exercises: [
              _ExerciseItem(
                id: 'deadlift',
                name: 'Deadlift',
                meta: 'Posterior Chain • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'rowing',
                name: 'Rowing',
                meta: 'Mid Back • 3 Sets',
                icon: Icons.sync_alt_rounded,
              ),
              _ExerciseItem(
                id: 'lat-pulldown',
                name: 'Lat pulldown',
                meta: 'Lats • 3 Sets',
                icon: Icons.arrow_downward_rounded,
              ),
              _ExerciseItem(
                id: 'single-arm-db-row',
                name: 'Single-arm dumbbell row',
                meta: 'Unilateral Lats • 3 Sets',
                icon: Icons.sports_gymnastics_rounded,
              ),
            ],
          ),
          _MuscleGroup(
            name: 'Biceps',
            icon: Icons.bolt_rounded,
            accentColor: _brandBlue,
            exercises: [
              _ExerciseItem(
                id: 'bicep-curls',
                name: 'Bicep curls',
                meta: 'Short & Long Head • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'hammer-curls',
                name: 'Hammer curls',
                meta: 'Brachialis • 3 Sets',
                icon: Icons.sports_gymnastics_rounded,
              ),
              _ExerciseItem(
                id: 'concentration-curls',
                name: 'Concentration curls',
                meta: 'Peak Isolation • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
            ],
          ),
        ];

      case WorkoutCategory.shoulderCardio:
        return const [
          _MuscleGroup(
            name: 'Shoulders',
            icon: Icons.accessibility_new_rounded,
            accentColor: _brandCrimson,
            exercises: [
              _ExerciseItem(
                id: 'shoulder-press',
                name: 'Shoulder press',
                meta: 'Front Delts • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'lateral-raises',
                name: 'Lateral raises',
                meta: 'Side Delts • 3 Sets',
                icon: Icons.sync_alt_rounded,
              ),
              _ExerciseItem(
                id: 'rear-flys',
                name: 'Rear flys',
                meta: 'Rear Delts • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'upright-row',
                name: 'Upright row',
                meta: 'Traps & Delts • 3 Sets',
                icon: Icons.height_rounded,
              ),
              _ExerciseItem(
                id: 'face-pulls',
                name: 'Face pulls',
                meta: 'Rear Delts • 3 Sets',
                icon: Icons.sync_alt_rounded,
              ),
              _ExerciseItem(
                id: 'shoulder-dips',
                name: 'Dips',
                meta: 'Front Delt & Dip • 3 Sets',
                icon: Icons.arrow_downward_rounded,
              ),
            ],
          ),
          _MuscleGroup(
            name: 'Cardio',
            icon: Icons.directions_run_rounded,
            accentColor: _brandCrimson,
            exercises: [
              _ExerciseItem(
                id: 'incline-walk',
                name: 'Incline treadmill walk',
                meta: 'Zone 2 • 20 min',
                icon: Icons.directions_walk_rounded,
              ),
              _ExerciseItem(
                id: 'assault-bike',
                name: 'Assault bike sprints',
                meta: 'HIIT • 10 Rounds',
                icon: Icons.directions_run_rounded,
              ),
            ],
          ),
        ];

      case WorkoutCategory.legsForearms:
        return const [
          _MuscleGroup(
            name: 'Legs',
            icon: Icons.directions_walk_rounded,
            accentColor: _brandEmerald,
            exercises: [
              _ExerciseItem(
                id: 'weighted-squats',
                name: 'Weighted squats',
                meta: 'Quads & Glutes • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'leg-press-wide',
                name: 'Leg press (wide)',
                meta: 'Inner Quads & Glutes • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'leg-press-narrow',
                name: 'Leg press (narrow)',
                meta: 'Outer Sweep • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'leg-press-high',
                name: 'Leg press (high)',
                meta: 'Hamstrings & Glutes • 3 Sets',
                icon: Icons.arrow_upward_rounded,
              ),
              _ExerciseItem(
                id: 'calf-raises',
                name: 'Calf raises',
                meta: 'Gastrocnemius & Soleus • 3 Sets',
                icon: Icons.height_rounded,
              ),
            ],
          ),
          _MuscleGroup(
            name: 'Forearms',
            icon: Icons.pan_tool_rounded,
            accentColor: _brandEmerald,
            exercises: [
              _ExerciseItem(
                id: 'palm-down-wrist-curls',
                name: 'Palm-down wrist curls',
                meta: 'Extensors • 3 Sets',
                icon: Icons.fitness_center_rounded,
              ),
              _ExerciseItem(
                id: 'reverse-curls',
                name: 'Reverse curls',
                meta: 'Brachioradialis • 3 Sets',
                icon: Icons.sports_gymnastics_rounded,
              ),
            ],
          ),
        ];
    }
  }

  Future<void> _loadPersistedSets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      final rawDates = prefs.getString(_datesStorageKey);
      final rawHistory = prefs.getString(_historyStorageKey);
      final loaded = <String, List<String>>{};
      final loadedDates = <String, String>{};
      final loadedHistory = <String, List<ExerciseSessionRecord>>{};

      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is List) {
            loaded[key] = value.map((e) => e.toString()).toList();
          }
        });
      }
      if (rawDates != null && rawDates.isNotEmpty) {
        final decodedDates = jsonDecode(rawDates) as Map<String, dynamic>;
        decodedDates.forEach((key, value) {
          if (value != null) {
            loadedDates[key] = value.toString();
          }
        });
      }
      if (rawHistory != null && rawHistory.isNotEmpty) {
        final decodedHist = jsonDecode(rawHistory) as Map<String, dynamic>;
        decodedHist.forEach((exId, listVal) {
          if (listVal is List) {
            loadedHistory[exId] = listVal
                .whereType<Map<String, dynamic>>()
                .map(ExerciseSessionRecord.fromMap)
                .toList();
          }
        });
      }
      if (mounted) {
        setState(() {
          _loggedSets = loaded;
          _loggedSetDates = loadedDates;
          _exerciseHistory = loadedHistory;
        });
      }
    } catch (_) {}
  }

  Future<void> _persistSets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_loggedSets));
      await prefs.setString(_datesStorageKey, jsonEncode(_loggedSetDates));

      final serializedHistoryAll = <String, dynamic>{};
      final categoryHistory = <String, List<Map<String, dynamic>>>{};
      final categoryExerciseIds = _muscles
          .expand((m) => m.exercises)
          .map((e) => e.id)
          .toSet();

      _exerciseHistory.forEach((exId, records) {
        final maps = records.map((r) => r.toMap()).toList();
        serializedHistoryAll[exId] = maps;
        if (categoryExerciseIds.contains(exId)) {
          categoryHistory[exId] = maps;
        }
      });

      await prefs.setString(
        _historyStorageKey,
        jsonEncode(serializedHistoryAll),
      );
      await CloudSyncService().pushExerciseSets(
        categoryId: widget.category.id,
        exercises: _loggedSets,
        history: categoryHistory,
      );
    } catch (_) {}
  }

  int get _loggedCount {
    return _loggedSets.values
        .where((tokens) => ExerciseSetEntry.parseList(tokens).isNotEmpty)
        .length;
  }

  List<ExerciseSetEntry> _parsedSets(String exId) {
    final arr = _loggedSets[exId];
    if (arr == null) return const [];
    return ExerciseSetEntry.parseList(arr);
  }

  String _formatSetsSummary(List<ExerciseSetEntry> sets) {
    if (sets.isEmpty) return '';
    final hasReps = sets.any((s) => s.hasExplicitReps);
    if (!hasReps) {
      final weights = sets.map((s) => ExerciseSetEntry.formatNumber(s.weight));
      return '${weights.join(' • ')} kg';
    }
    final parts = sets.map((s) => s.formatDisplay()).join(' • ');
    final volStr =
        ExerciseSetEntry.formatNumber(ExerciseSetEntry.calculateVolume(sets));
    return '$parts • Vol $volStr kg';
  }

  Future<void> _openSetLoggerModal(_ExerciseItem exercise) async {
    final now = DateTime.now();
    final todayStr = StreakService.formatDate(now);
    final existing = _loggedSets[exercise.id];
    final initialTokens =
        (existing != null && existing.length >= 3) ? existing : ['', '', ''];
    final records = WorkoutAnalyticsHelper.summarizeExerciseRecords(
      _exerciseHistory[exercise.id] ?? const [],
      currentDateString: todayStr,
    );

    final result = await showDialog<List<String>>(
      context: context,
      barrierDismissible: true,
      barrierColor: _bgContainerLowest.withValues(alpha: 0.8),
      builder: (_) => _SetLoggerDialog(
        exerciseName: exercise.name,
        initialSetTokens: initialTokens,
        previousSession: records.previousSession,
        prWeight: records.prWeight,
        prVolume: records.prVolume,
      ),
    );

    if (result == null || !mounted) return;

    final parsedSets = ExerciseSetEntry.parseList(result);
    setState(() {
      if (parsedSets.isNotEmpty) {
        _loggedSets[exercise.id] = result.map((e) => e.trim()).toList();
        _loggedSetDates[exercise.id] = now.toIso8601String();

        final existingList = List<ExerciseSessionRecord>.from(
          _exerciseHistory[exercise.id] ?? const [],
        );
        existingList.removeWhere((s) => s.dateString == todayStr);
        existingList.add(
          ExerciseSessionRecord(
            exerciseId: exercise.id,
            categoryId: widget.category.id,
            dateString: todayStr,
            timestamp: now,
            sets: parsedSets,
          ),
        );
        existingList.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        _exerciseHistory[exercise.id] = existingList;
      } else {
        _loggedSets.remove(exercise.id);
        _loggedSetDates.remove(exercise.id);
        final existingList = List<ExerciseSessionRecord>.from(
          _exerciseHistory[exercise.id] ?? const [],
        )..removeWhere((s) => s.dateString == todayStr);
        if (existingList.isEmpty) {
          _exerciseHistory.remove(exercise.id);
        } else {
          _exerciseHistory[exercise.id] = existingList;
        }
      }
    });

    await _persistSets();
  }

  Future<void> _finishAndSaveWorkout() async {
    final streakService = context.read<StreakService>();
    if (streakService.isCompletedToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E3A8A),
          content: Text('Today\'s single daily completion is already recorded.'),
        ),
      );
      Navigator.of(context).pop(false);
      return;
    }

    if (_isSavingWorkout) return;
    setState(() => _isSavingWorkout = true);

    try {
      final loggedExercises = <String, List<String>>{};
      final summaryParts = <String>[];
      double totalWorkoutVolume = 0;

      for (final group in _muscles) {
        for (final ex in group.exercises) {
          final parsed = _parsedSets(ex.id);
          if (parsed.isNotEmpty) {
            loggedExercises[ex.id] = parsed.map((s) => s.toToken()).toList();
            totalWorkoutVolume += ExerciseSetEntry.calculateVolume(parsed);
            final displaySets = parsed.map((s) => s.formatDisplay()).join(' / ');
            summaryParts.add('${ex.name}: $displaySets');
          }
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final summaryPayload = {
        'splitKey': widget.category.id,
        'splitTitle': widget.category.displayName,
        'loggedCount': loggedExercises.length,
        'totalVolume': totalWorkoutVolume,
        'exercises': loggedExercises,
        'savedAt': DateTime.now().toIso8601String(),
      };
      await prefs.setString(
        AppConstants.scopedUserKey(
          'maxxi_last_workout_summary',
          DatabaseService().activeUserId,
        ),
        jsonEncode(summaryPayload),
      );
      await _persistSets();

      final notesList = <String>[
        if (totalWorkoutVolume > 0)
          'Total Vol ${ExerciseSetEntry.formatNumber(totalWorkoutVolume)} kg',
        ...summaryParts,
      ];

      await streakService.logWorkout(
        category: widget.category,
        notes: notesList.isNotEmpty ? notesList.join(' • ') : null,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E3A8A),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${widget.category.displayName} saved (${loggedExercises.length} exercises)! Streak Safe: ${streakService.streakCount} days.',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingWorkout = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompletedToday = context.watch<StreakService>().isCompletedToday;

    return Scaffold(
      backgroundColor: _bgSurface,
      body: SafeArea(
        child: Column(
          children: [
            // Contextual Task Flow Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: _bgSurface,
                border: Border(
                  bottom: BorderSide(color: _outlineVariant, width: 1),
                ),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).pop(false),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _bgContainerHigh,
                        shape: BoxShape.circle,
                        border: Border.all(color: _outlineVariant),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: _onSurface,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.category.displayName,
                          style: const TextStyle(
                            color: _onSurface,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const Text(
                          'Select a muscle to log sets',
                          style: TextStyle(
                            color: _onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: _bgContainerHigh,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _outlineVariant),
                    ),
                    child: Text(
                      '$_loggedCount Logged',
                      style: const TextStyle(
                        color: _brandEmerald,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Collapsible Muscle Group Menus
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _muscles.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final muscle = _muscles[index];
                  final isOpen = _expandedIndices.contains(index);

                  return Container(
                    decoration: BoxDecoration(
                      color: _bgContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              if (isOpen) {
                                _expandedIndices.remove(index);
                              } else {
                                _expandedIndices.add(index);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: const BoxDecoration(
                                    color: _bgContainerHigh,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    muscle.icon,
                                    color: muscle.accentColor,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        muscle.name,
                                        style: const TextStyle(
                                          color: _onSurface,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${muscle.exercises.length} exercises',
                                        style: const TextStyle(
                                          color: _onSurfaceVariant,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: isOpen ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 120),
                                  child: const Icon(
                                    Icons.expand_more_rounded,
                                    color: _onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isOpen)
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: _outlineVariant),
                              ),
                            ),
                            child: Column(
                              children: muscle.exercises.map((ex) {
                                final parsed = _parsedSets(ex.id);
                                final hasLogged = parsed.isNotEmpty;
                                final todayStr =
                                    StreakService.formatDate(DateTime.now());
                                final records =
                                    WorkoutAnalyticsHelper.summarizeExerciseRecords(
                                  _exerciseHistory[ex.id] ?? const [],
                                  currentDateString: todayStr,
                                );
                                final subtitleText = hasLogged
                                    ? _formatSetsSummary(parsed)
                                    : (records.previousSession != null
                                        ? 'Prev: ${records.previousSession!.sets.map((s) => s.formatDisplay()).join(' • ')}'
                                        : ex.meta);

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    onTap: () => _openSetLoggerModal(ex),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: _bgContainerLow,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: hasLogged
                                              ? _brandEmerald.withValues(
                                                  alpha: 0.45)
                                              : _outlineVariant,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: _bgContainerHigh,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              ex.icon,
                                              color: muscle.accentColor,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        ex.name,
                                                        style: const TextStyle(
                                                          color: _onSurface,
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                    if (records.prWeight !=
                                                        null) ...[
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: _brandOrange
                                                              .withValues(
                                                                  alpha: 0.16),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                        ),
                                                        child: Text(
                                                          'PR ${ExerciseSetEntry.formatNumber(records.prWeight!)} kg',
                                                          style:
                                                              const TextStyle(
                                                            color: _brandOrange,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  subtitleText,
                                                  style: TextStyle(
                                                    color: hasLogged
                                                        ? _brandEmerald
                                                        : (records
                                                                    .previousSession !=
                                                                null
                                                            ? _brandBlue
                                                            : _onSurfaceVariant),
                                                    fontSize: 12,
                                                    fontWeight: hasLogged
                                                        ? FontWeight.w600
                                                        : FontWeight.w400,
                                                    fontFeatures: hasLogged
                                                        ? const [
                                                            FontFeature
                                                                .tabularFigures()
                                                          ]
                                                        : null,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                            color: _onSurfaceVariant,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Sticky Bottom Action Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: _bgSurface,
                border: Border(
                  top: BorderSide(color: _outlineVariant, width: 1),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isCompletedToday ? _bgContainerHigh : _brandOrange,
                    foregroundColor:
                        isCompletedToday ? _onSurfaceVariant : _bgSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: (_isSavingWorkout || isCompletedToday)
                      ? null
                      : _finishAndSaveWorkout,
                  icon: _isSavingWorkout
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _bgSurface,
                          ),
                        )
                      : const Icon(Icons.check_circle_rounded, size: 20),
                  label: Text(
                    isCompletedToday
                        ? 'Daily Completion Done (1/1)'
                        : (_isSavingWorkout
                            ? 'Saving Workout...'
                            : 'Finish & Save Workout'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetLoggerDialog extends StatefulWidget {
  final String exerciseName;
  final List<String> initialSetTokens;
  final ExerciseSessionRecord? previousSession;
  final double? prWeight;
  final double? prVolume;

  const _SetLoggerDialog({
    required this.exerciseName,
    required this.initialSetTokens,
    this.previousSession,
    this.prWeight,
    this.prVolume,
  });

  @override
  State<_SetLoggerDialog> createState() => _SetLoggerDialogState();
}

class _SetLoggerDialogState extends State<_SetLoggerDialog> {
  final ScrollController _scrollController = ScrollController();
  late final List<TextEditingController> _weightControllers;
  late final List<TextEditingController> _repsControllers;
  late final List<bool> _doubledSets;
  late bool _prefer12Reps;

  @override
  void initState() {
    super.initState();
    _weightControllers = [];
    _repsControllers = [];
    _doubledSets = [];
    var hasCustomNon12Reps = false;

    for (final raw in widget.initialSetTokens) {
      final parsed = ExerciseSetEntry.tryParse(raw);
      if (parsed != null && parsed.hasExplicitReps && parsed.reps != 12) {
        hasCustomNon12Reps = true;
      }
      _weightControllers.add(
        TextEditingController(
          text: parsed != null ? ExerciseSetEntry.formatNumber(parsed.weight) : '',
        ),
      );
      _repsControllers.add(
        TextEditingController(
          text: (parsed != null && parsed.hasExplicitReps)
              ? parsed.reps.toString()
              : '12',
        ),
      );
      _doubledSets.add(false);
    }

    // Default Prefer 12 rps toggle to ON unless existing logged sets use custom reps.
    _prefer12Reps = !hasCustomNon12Reps;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final c in _weightControllers) {
      c.dispose();
    }
    for (final c in _repsControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _togglePrefer12Reps() {
    setState(() {
      _prefer12Reps = !_prefer12Reps;
      if (!_prefer12Reps) {
        for (final controller in _repsControllers) {
          if (controller.text.trim().isEmpty) {
            controller.text = '12';
          }
        }
      }
    });
  }

  void _toggleDoubleWeight(int index) {
    if (index < 0 || index >= _doubledSets.length) return;
    setState(() {
      _doubledSets[index] = !_doubledSets[index];
    });
  }

  void _addSet() {
    setState(() {
      _weightControllers.add(TextEditingController());
      _repsControllers.add(TextEditingController(text: '12'));
      _doubledSets.add(false);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _removeSetAt(int index) {
    if (index < 3 || index >= _weightControllers.length) return;
    final w = _weightControllers.removeAt(index);
    final r = _repsControllers.removeAt(index);
    _doubledSets.removeAt(index);
    w.dispose();
    r.dispose();
    setState(() {});
  }

  List<String> _collectTokens() {
    final tokens = <String>[];
    for (int i = 0; i < _weightControllers.length; i++) {
      final rawWeight = double.tryParse(_weightControllers[i].text.trim());
      if (rawWeight == null || rawWeight <= 0) {
        tokens.add('');
        continue;
      }
      final effectiveWeight = _doubledSets[i] ? rawWeight * 2 : rawWeight;
      final r =
          _prefer12Reps ? 12 : int.tryParse(_repsControllers[i].text.trim());
      final wStr = ExerciseSetEntry.formatNumber(effectiveWeight);
      if (r != null && r > 0) {
        tokens.add('${wStr}x$r');
      } else {
        tokens.add(wStr);
      }
    }
    return tokens;
  }

  double _currentSessionVolume() {
    final entries = ExerciseSetEntry.parseList(_collectTokens());
    return ExerciseSetEntry.calculateVolume(entries);
  }

  InputDecoration _compactFieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: _MuscleExercisesScreenState._onSurfaceVariant,
        fontSize: 13,
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      filled: true,
      fillColor: _MuscleExercisesScreenState._bgContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(
          color: _MuscleExercisesScreenState._outlineVariant,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(
          color: _MuscleExercisesScreenState._outlineVariant,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(
          color: _MuscleExercisesScreenState._brandOrange,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxListHeight = MediaQuery.of(context).size.height * 0.42;
    final liveVolume = _currentSessionVolume();
    final hasPrev = widget.previousSession != null;
    final hasPr = widget.prWeight != null;

    return Dialog(
      backgroundColor: _MuscleExercisesScreenState._bgContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(
          color: _MuscleExercisesScreenState._outlineVariant,
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Modal Header with Prefer 12 rps Toggle
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.exerciseName,
                        style: const TextStyle(
                          color: _MuscleExercisesScreenState._onSurface,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _prefer12Reps
                            ? 'Enter weight (kg) per set (12 reps)'
                            : 'Enter weight (kg) & reps per set',
                        style: const TextStyle(
                          color: _MuscleExercisesScreenState._onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _Prefer12RpsSwitch(
                  value: _prefer12Reps,
                  onTap: _togglePrefer12Reps,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Previous Workout Benchmark, PR & Live Session Volume Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _MuscleExercisesScreenState._bgContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _MuscleExercisesScreenState._outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        hasPr
                            ? 'PR: ${ExerciseSetEntry.formatNumber(widget.prWeight!)} kg'
                            : 'PR: —',
                        style: const TextStyle(
                          color: _MuscleExercisesScreenState._brandOrange,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'Session Vol: ${ExerciseSetEntry.formatNumber(liveVolume)} kg',
                        style: const TextStyle(
                          color: _MuscleExercisesScreenState._brandEmerald,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasPrev
                        ? 'Previous (${DateFormat('dd MMM yyyy').format(widget.previousSession!.timestamp)}): ${widget.previousSession!.sets.map((s) => s.formatDisplay()).join(' • ')}'
                        : 'Previous: No prior session logged',
                    style: TextStyle(
                      color: hasPrev
                          ? _MuscleExercisesScreenState._brandBlue
                          : _MuscleExercisesScreenState._onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Scrollable Sets Container
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxListHeight),
              child: ListView.separated(
                controller: _scrollController,
                shrinkWrap: true,
                itemCount: _weightControllers.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final setNumber = idx + 1;
                  final isDoubled = _doubledSets[idx];

                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _MuscleExercisesScreenState._bgContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _MuscleExercisesScreenState._outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Set $setNumber',
                          style: const TextStyle(
                            color: _MuscleExercisesScreenState._onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              _DoubleDumbbellButton(
                                buttonKey: Key('double_weight_btn_$idx'),
                                isDoubled: isDoubled,
                                onTap: () => _toggleDoubleWeight(idx),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                flex: 3,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: _prefer12Reps ? 86 : 68,
                                    minWidth: 42,
                                  ),
                                  child: TextField(
                                    key: Key('weight_field_$idx'),
                                    controller: _weightControllers[idx],
                                    onChanged: (_) => setState(() {}),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: _MuscleExercisesScreenState
                                          ._onSurface,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                    decoration: _compactFieldDecoration('0'),
                                  ),
                                ),
                              ),
                              if (_prefer12Reps) ...[
                                const SizedBox(width: 6),
                                const Text(
                                  'kg',
                                  style: TextStyle(
                                    color: _MuscleExercisesScreenState
                                        ._onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ] else ...[
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 5),
                                  child: Text(
                                    '×',
                                    style: TextStyle(
                                      color: _MuscleExercisesScreenState
                                          ._onSurfaceVariant,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Flexible(
                                  flex: 2,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 60,
                                      minWidth: 38,
                                    ),
                                    child: TextField(
                                      key: Key('reps_field_$idx'),
                                      controller: _repsControllers[idx],
                                      onChanged: (_) => setState(() {}),
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _MuscleExercisesScreenState
                                            ._onSurface,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                      decoration: _compactFieldDecoration('12'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'reps',
                                  style: TextStyle(
                                    color: _MuscleExercisesScreenState
                                        ._onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (setNumber >= 4) ...[
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: () => _removeSetAt(idx),
                                  borderRadius: BorderRadius.circular(14),
                                  child: const Padding(
                                    padding: EdgeInsets.all(2),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: _MuscleExercisesScreenState
                                          ._darkError,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // Add Set Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: _MuscleExercisesScreenState._bgContainer,
                  foregroundColor: _MuscleExercisesScreenState._onSurface,
                  side: const BorderSide(
                    color: _MuscleExercisesScreenState._outlineVariant,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: _addSet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Add Set',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Modal Footer Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: _MuscleExercisesScreenState._bgContainer,
                    foregroundColor: _MuscleExercisesScreenState._onSurface,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _MuscleExercisesScreenState._brandOrange,
                    foregroundColor: _MuscleExercisesScreenState._bgSurface,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(_collectTokens());
                  },
                  child: const Text(
                    'Save Sets',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Prefer12RpsSwitch extends StatelessWidget {
  final bool value;
  final VoidCallback onTap;

  const _Prefer12RpsSwitch({
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: 'Prefer 12 reps',
      child: InkWell(
        key: const Key('rps_12_toggle'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              width: 48,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value
                    ? _MuscleExercisesScreenState._brandOrange
                    : _MuscleExercisesScreenState._bgContainer,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: value
                      ? _MuscleExercisesScreenState._brandOrange
                      : _MuscleExercisesScreenState._outlineVariant,
                ),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                alignment:
                    value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: value
                        ? _MuscleExercisesScreenState._bgSurface
                        : _MuscleExercisesScreenState._bgContainerLow,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: value
                      ? const Text(
                          '12',
                          style: TextStyle(
                            color: _MuscleExercisesScreenState._onSurface,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'rps',
              style: TextStyle(
                color: _MuscleExercisesScreenState._onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoubleDumbbellButton extends StatelessWidget {
  final Key buttonKey;
  final bool isDoubled;
  final VoidCallback onTap;

  const _DoubleDumbbellButton({
    required this.buttonKey,
    required this.isDoubled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: isDoubled,
      label: 'Double weight for both dumbbells',
      child: Tooltip(
        message: 'Double weight (2×)',
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDoubled
                  ? _MuscleExercisesScreenState._brandOrange
                      .withValues(alpha: 0.16)
                  : _MuscleExercisesScreenState._bgContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDoubled
                    ? _MuscleExercisesScreenState._brandOrange
                    : _MuscleExercisesScreenState._outlineVariant,
                width: isDoubled ? 1.4 : 1.0,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      'assets/icon/dumbbell_2x_btn.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                if (isDoubled)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _MuscleExercisesScreenState._brandOrange
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
                if (isDoubled)
                  Positioned(
                    right: 2,
                    top: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 0.5),
                      decoration: BoxDecoration(
                        color: _MuscleExercisesScreenState._bgSurface
                            .withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '2×',
                        style: TextStyle(
                          color: _MuscleExercisesScreenState._brandOrange,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
