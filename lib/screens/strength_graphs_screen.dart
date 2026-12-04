import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/exercise_log.dart';
import '../services/database_service.dart';
import '../services/streak_service.dart';

class GraphSeries {
  final String id;
  final String name;
  final Color color;
  final List<PlottedPoint> points;
  final ExerciseRecordsSummary records;

  const GraphSeries({
    required this.id,
    required this.name,
    required this.color,
    required this.points,
    this.records = const ExerciseRecordsSummary(),
  });
}

class MuscleGraphConfig {
  final String key;
  final String title;
  final String subtitle;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final double maxY;
  final bool useVolume;
  final List<GraphSeries> series;

  const MuscleGraphConfig({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.unit,
    required this.icon,
    required this.accentColor,
    required this.maxY,
    this.useVolume = false,
    required this.series,
  });
}

class _SelectedPoint {
  final String seriesId;
  final PlottedPoint point;

  const _SelectedPoint({
    required this.seriesId,
    required this.point,
  });

  String formattedReadout(DateFormat dateFormat, {required bool isVolume}) {
    final valStr = '${ExerciseSetEntry.formatNumber(point.value)} kg${isVolume ? ' vol' : ''}';
    return '${point.weekLabel} (${dateFormat.format(point.date)}) • $valStr';
  }
}

class StrengthGraphsScreen extends StatefulWidget {
  const StrengthGraphsScreen({super.key});

  @override
  State<StrengthGraphsScreen> createState() => _StrengthGraphsScreenState();
}

class _StrengthGraphsScreenState extends State<StrengthGraphsScreen> {
  static const Color _bgSurface = Color(0xFF10141A);
  static const Color _bgContainerLowest = Color(0xFF0A0E14);
  static const Color _bgContainerLow = Color(0xFF181C22);
  static const Color _bgContainer = Color(0xFF1C2026);
  static const Color _bgContainerHigh = Color(0xFF262A31);
  static const Color _outlineVariant = Color(0xFF2D3137);
  static const Color _onSurface = Color(0xFFDFE2EB);
  static const Color _onSurfaceVariant = Color(0xFFA8ABB3);
  static const Color _mutedOutline = Color(0xFF8D9199);
  static const Color _brandOrange = Color(0xFFF97316);
  static const Color _brandEmerald = Color(0xFF10B981);
  static const Color _brandBlue = Color(0xFF3B82F6);
  static const Color _brandCrimson = Color(0xFFEF4444);
  static const Color _secondaryBlueContainer = Color(0xFF0566D9);
  static const Color _secondaryBlueOnContainer = Color(0xFFE6ECFF);
  static const Color _brandPurple = Color(0xFFA855F7);
  static const Color _brandCyan = Color(0xFF06B6D4);

  static const List<String> _weeks = WorkoutAnalyticsHelper.weekLabels;
  static final DateFormat _pointDateFormat = DateFormat('dd MMM yyyy');

  final Set<String> _expandedKeys = {'self-weight', 'chest'};
  final Map<String, String?> _isolatedSeriesByCard = {};
  final Map<String, bool> _volumeModeByCard = {};
  final Map<String, _SelectedPoint?> _selectedPointByCard = {};

  Map<String, List<ExerciseSessionRecord>> _exerciseSessionsById = {};
  String? _loadedUserScope;
  String? _loadedStateSignature;

  @override
  void initState() {
    super.initState();
    _loadLiveExerciseHistory();
  }

  Future<void> _loadLiveExerciseHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final db = DatabaseService();
      final userScope = db.activeUserId;
      final workouts = await db.getAllWorkouts(limit: 50);

      final latestWorkoutByCategory = <String, DateTime>{};
      for (final w in workouts) {
        latestWorkoutByCategory.putIfAbsent(w.category.id, () => w.timestamp);
      }

      final sessionsByExercise = <String, List<ExerciseSessionRecord>>{};

      // 1. Load full date-keyed session history if present
      final historyKey = AppConstants.scopedUserKey(
        'maxxi_exercise_history',
        userScope,
      );
      final rawHistory = prefs.getString(historyKey);
      if (rawHistory != null && rawHistory.isNotEmpty) {
        final decoded = jsonDecode(rawHistory) as Map<String, dynamic>;
        decoded.forEach((exId, listVal) {
          if (listVal is List) {
            final recs = listVal
                .whereType<Map<String, dynamic>>()
                .map(ExerciseSessionRecord.fromMap)
                .where((r) => r.sets.isNotEmpty)
                .toList();
            if (recs.isNotEmpty) {
              sessionsByExercise[exId] = recs;
            }
          }
        });
      }

      // 2. Fold any active sets saved per category cleanly onto their real session date
      for (final category in WorkoutCategory.values) {
        final scopedSetsKey = AppConstants.scopedUserKey(
          'maxxi_logged_sets_${category.id}',
          userScope,
        );
        final scopedDatesKey = AppConstants.scopedUserKey(
          'maxxi_logged_set_dates_${category.id}',
          userScope,
        );

        final rawDates = prefs.getString(scopedDatesKey);
        final perExerciseDate = <String, DateTime>{};
        if (rawDates != null && rawDates.isNotEmpty) {
          final decodedDates = jsonDecode(rawDates) as Map<String, dynamic>;
          decodedDates.forEach((exId, value) {
            final parsed = DateTime.tryParse(value.toString());
            if (parsed != null) {
              perExerciseDate[exId] = parsed;
            }
          });
        }

        final rawSets = prefs.getString(scopedSetsKey);
        if (rawSets != null && rawSets.isNotEmpty) {
          final decoded = jsonDecode(rawSets) as Map<String, dynamic>;
          decoded.forEach((exId, value) {
            if (value is List) {
              final sets = ExerciseSetEntry.parseList(value);
              if (sets.isNotEmpty) {
                final sessionTs = perExerciseDate[exId] ??
                    latestWorkoutByCategory[category.id] ??
                    DateTime.now();
                final dateStr = StreakService.formatDate(sessionTs);
                final existingList = List<ExerciseSessionRecord>.from(
                  sessionsByExercise[exId] ?? const [],
                );
                // Only add if this exact calendar date isn't already recorded in history
                if (!existingList.any((s) => s.dateString == dateStr)) {
                  existingList.add(
                    ExerciseSessionRecord(
                      exerciseId: exId,
                      categoryId: category.id,
                      dateString: dateStr,
                      timestamp: sessionTs,
                      sets: sets,
                    ),
                  );
                  sessionsByExercise[exId] = existingList;
                }
              }
            }
          });
        }
      }

      if (mounted) {
        setState(() {
          _loadedUserScope = userScope;
          _exerciseSessionsById = sessionsByExercise;
        });
      }
    } catch (_) {}
  }

  double _computeMaxY(List<GraphSeries> seriesList, {double defaultMax = 100}) {
    double highest = 0;
    for (final s in seriesList) {
      for (final pt in s.points) {
        if (pt.value > highest) highest = pt.value;
      }
    }
    if (highest <= 0) return defaultMax;
    final padded = (highest * 1.25).ceilToDouble();
    final step = highest >= 400 ? 100 : (highest >= 150 ? 25 : 10);
    final rounded = ((padded / step).ceil() * step).toDouble();
    return math.max(defaultMax, rounded);
  }

  List<MuscleGraphConfig> _buildConfigs(StreakService streakService) {
    final todayStr = StreakService.formatDate(DateTime.now());
    final selfWeightPoints =
        WorkoutAnalyticsHelper.bucketCheckInsByWeek(streakService.checkIns);

    List<GraphSeries> buildSeries(
      List<({String id, String name, Color color})> defs, {
      required bool useVolume,
    }) {
      return defs.map((d) {
        final sessions = _exerciseSessionsById[d.id] ?? const [];
        final points = WorkoutAnalyticsHelper.bucketSessionsByWeek(
          sessions: sessions,
          useVolume: useVolume,
        );
        final records = WorkoutAnalyticsHelper.summarizeExerciseRecords(
          sessions,
          currentDateString: todayStr,
        );
        return GraphSeries(
          id: d.id,
          name: d.name,
          color: d.color,
          points: points,
          records: records,
        );
      }).toList();
    }

    final selfWeightSeries = GraphSeries(
      id: 'bodyweight',
      name: 'Self Weight',
      color: _brandEmerald,
      points: selfWeightPoints,
    );

    final chestVol = _volumeModeByCard['chest'] ?? false;
    final chestSeries = buildSeries(const [
      (id: 'flat-press', name: 'Flat press', color: _brandEmerald),
      (id: 'incline-press', name: 'Incline press', color: _brandBlue),
      (id: 'lower-chest', name: 'Lower chest', color: _brandOrange),
      (id: 'chest-flys', name: 'Chest flys', color: _brandCrimson),
    ], useVolume: chestVol);

    final tricepsVol = _volumeModeByCard['triceps'] ?? false;
    final tricepSeries = buildSeries(const [
      (id: 'pushdowns', name: 'Pushdowns', color: _brandBlue),
      (id: 'kickbacks', name: 'Kickbacks', color: _brandEmerald),
      (id: 'overhead-extension', name: 'Overhead extension', color: _brandOrange),
      (id: 'tricep-dips', name: 'Dips', color: _brandCrimson),
    ], useVolume: tricepsVol);

    final backVol = _volumeModeByCard['back'] ?? false;
    final backSeries = buildSeries(const [
      (id: 'deadlift', name: 'Deadlift', color: _brandCrimson),
      (id: 'rowing', name: 'Rowing', color: _brandEmerald),
      (id: 'lat-pulldown', name: 'Lat pulldown', color: _brandBlue),
      (id: 'single-arm-db-row', name: 'Single-arm DB row', color: _brandOrange),
    ], useVolume: backVol);

    final bicepsVol = _volumeModeByCard['biceps'] ?? false;
    final bicepSeries = buildSeries(const [
      (id: 'bicep-curls', name: 'Bicep curls', color: _brandBlue),
      (id: 'hammer-curls', name: 'Hammer curls', color: _brandEmerald),
      (id: 'concentration-curls', name: 'Concentration curls', color: _brandOrange),
    ], useVolume: bicepsVol);

    final shouldersVol = _volumeModeByCard['shoulders'] ?? false;
    final shoulderSeries = buildSeries(const [
      (id: 'shoulder-press', name: 'Shoulder press', color: _brandBlue),
      (id: 'lateral-raises', name: 'Lateral raises', color: _brandEmerald),
      (id: 'rear-flys', name: 'Rear flys', color: _brandPurple),
      (id: 'upright-row', name: 'Upright row', color: _brandCyan),
      (id: 'face-pulls', name: 'Face pulls', color: _brandCrimson),
      (id: 'shoulder-dips', name: 'Dips', color: _brandOrange),
    ], useVolume: shouldersVol);

    final legsVol = _volumeModeByCard['legs'] ?? false;
    final legSeries = buildSeries(const [
      (id: 'weighted-squats', name: 'Weighted squats', color: _brandBlue),
      (id: 'leg-press-wide', name: 'Leg press (wide)', color: _brandOrange),
      (id: 'leg-press-narrow', name: 'Leg press (narrow)', color: _brandEmerald),
      (id: 'leg-press-high', name: 'Leg press (high)', color: _brandPurple),
      (id: 'calf-raises', name: 'Calf raises', color: _brandCyan),
    ], useVolume: legsVol);

    final forearmsVol = _volumeModeByCard['forearms'] ?? false;
    final forearmSeries = buildSeries(const [
      (id: 'palm-down-wrist-curls', name: 'Palm-down wrist curls', color: _brandEmerald),
      (id: 'reverse-curls', name: 'Reverse curls', color: _brandBlue),
    ], useVolume: forearmsVol);

    return [
      MuscleGraphConfig(
        key: 'self-weight',
        title: 'Self Weight',
        subtitle: 'Bodyweight trend • Single line',
        unit: 'Bodyweight (kg)',
        icon: Icons.monitor_weight_rounded,
        accentColor: _brandEmerald,
        maxY: _computeMaxY([selfWeightSeries], defaultMax: 100),
        series: [selfWeightSeries],
      ),
      MuscleGraphConfig(
        key: 'chest',
        title: 'Chest',
        subtitle: 'Flat press • Incline press • Lower chest • Chest flys',
        unit: chestVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.fitness_center_rounded,
        accentColor: _brandOrange,
        maxY: _computeMaxY(chestSeries, defaultMax: chestVol ? 500 : 100),
        useVolume: chestVol,
        series: chestSeries,
      ),
      MuscleGraphConfig(
        key: 'triceps',
        title: 'Triceps',
        subtitle: 'Pushdowns • Kickbacks • Overhead extension • Dips',
        unit: tricepsVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandOrange,
        maxY: _computeMaxY(tricepSeries, defaultMax: tricepsVol ? 400 : 80),
        useVolume: tricepsVol,
        series: tricepSeries,
      ),
      MuscleGraphConfig(
        key: 'back',
        title: 'Back',
        subtitle: 'Deadlift • Rowing • Lat pulldown • Single-arm DB row',
        unit: backVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.accessibility_new_rounded,
        accentColor: _brandBlue,
        maxY: _computeMaxY(backSeries, defaultMax: backVol ? 600 : 160),
        useVolume: backVol,
        series: backSeries,
      ),
      MuscleGraphConfig(
        key: 'biceps',
        title: 'Biceps',
        subtitle: 'Bicep curls • Hammer curls • Concentration curls',
        unit: bicepsVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandBlue,
        maxY: _computeMaxY(bicepSeries, defaultMax: bicepsVol ? 300 : 60),
        useVolume: bicepsVol,
        series: bicepSeries,
      ),
      MuscleGraphConfig(
        key: 'shoulders',
        title: 'Shoulders',
        subtitle:
            'Shoulder press • Lateral raises • Rear flys • Upright row • Face pulls • Dips',
        unit: shouldersVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandCrimson,
        maxY: _computeMaxY(shoulderSeries, defaultMax: shouldersVol ? 400 : 80),
        useVolume: shouldersVol,
        series: shoulderSeries,
      ),
      MuscleGraphConfig(
        key: 'legs',
        title: 'Legs',
        subtitle: 'Weighted squats • Leg press (wide, narrow, high) • Calf raises',
        unit: legsVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.directions_walk_rounded,
        accentColor: _brandEmerald,
        maxY: _computeMaxY(legSeries, defaultMax: legsVol ? 800 : 200),
        useVolume: legsVol,
        series: legSeries,
      ),
      MuscleGraphConfig(
        key: 'forearms',
        title: 'Forearms',
        subtitle: 'Palm-down wrist curls • Reverse curls',
        unit: forearmsVol ? 'Session Volume (kg)' : 'Top Weight (kg)',
        icon: Icons.pan_tool_rounded,
        accentColor: _brandEmerald,
        maxY: _computeMaxY(forearmSeries, defaultMax: forearmsVol ? 250 : 50),
        useVolume: forearmsVol,
        series: forearmSeries,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final streakService = context.watch<StreakService>();
    final currentUserScope = DatabaseService().activeUserId;
    final signature =
        '$currentUserScope|${streakService.streakCount}|${streakService.isCompletedToday}|${streakService.checkIns.length}';

    if (_loadedUserScope != currentUserScope ||
        _loadedStateSignature != signature) {
      _loadedStateSignature = signature;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadLiveExerciseHistory();
        }
      });
    }

    final configs = _buildConfigs(streakService);
    final totalLoggedSeries = configs
        .expand((c) => c.series)
        .where((s) => s.points.isNotEmpty)
        .length;

    return Scaffold(
      backgroundColor: _bgSurface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            // App Header matching Strength Graphs design
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _bgContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _outlineVariant),
                      ),
                      child: const Icon(
                        Icons.show_chart_rounded,
                        color: _brandOrange,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Strength Graphs',
                          style: TextStyle(
                            color: _onSurface,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          'Expand a muscle • Tap a point to inspect',
                          style: TextStyle(
                            color: _onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _bgContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _outlineVariant),
                  ),
                  child: Text(
                    totalLoggedSeries > 0 ? '8 Wks' : '0 Logged',
                    style: TextStyle(
                      color: totalLoggedSeries > 0
                          ? _brandEmerald
                          : _onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Collapsible Muscle Group Graph Cards
            ...configs.map((config) {
              final isExpanded = _expandedKeys.contains(config.key);
              final selectedSeriesId = _isolatedSeriesByCard[config.key];
              final selectedPoint = _selectedPointByCard[config.key];

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildGraphCard(
                  config: config,
                  isExpanded: isExpanded,
                  selectedSeriesId: selectedSeriesId,
                  selectedPoint: selectedPoint,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildGraphCard({
    required MuscleGraphConfig config,
    required bool isExpanded,
    required String? selectedSeriesId,
    required _SelectedPoint? selectedPoint,
  }) {
    final isSingle = config.series.length == 1;
    final activeSeries = selectedSeriesId != null
        ? config.series.where((s) => s.id == selectedSeriesId).firstOrNull
        : null;

    final visibleSeries =
        activeSeries != null ? [activeSeries] : config.series;
    final visiblePoints = visibleSeries.expand((s) => s.points).toList();
    final hasChartData = visiblePoints.isNotEmpty;

    final peakVal = visiblePoints.isNotEmpty
        ? visiblePoints.map((p) => p.value).reduce(math.max)
        : 0.0;

    final latestSingleVal =
        isSingle && config.series.first.points.isNotEmpty
            ? config.series.first.points.last.value
            : 0.0;

    final headerLabel =
        activeSeries != null ? '${activeSeries.name} (kg)' : config.unit;
    final headerColor = activeSeries?.color ??
        (isSingle ? config.series.first.color : const Color(0xFFADC6FF));

    final selectedName = activeSeries?.name ??
        (isSingle ? config.series.first.name : 'All (${config.series.length})');
    final selectedColor = activeSeries?.color ??
        (isSingle ? config.series.first.color : _onSurface);

    final viewLabel = isSingle
        ? 'Single line'
        : (activeSeries != null ? 'Isolated' : 'All lines');

    final pointMatchesActive = selectedPoint != null &&
        hasChartData &&
        (isSingle || selectedPoint.seriesId == selectedSeriesId);
    final pointReadout = pointMatchesActive
        ? selectedPoint.formattedReadout(
            _pointDateFormat,
            isVolume: config.useVolume,
          )
        : (isSingle
            ? '${ExerciseSetEntry.formatNumber(latestSingleVal)} kg'
            : '${ExerciseSetEntry.formatNumber(peakVal)} kg${config.useVolume && hasChartData ? ' vol' : ''}');
    final metricLabel = pointMatchesActive
        ? 'Point value'
        : (isSingle
            ? 'Latest weight'
            : (config.useVolume ? 'Peak volume' : 'PR / Peak'));

    // Determine PR and Previous benchmark summary for active/muscle series
    double? bestPrWeight;
    DateTime? bestPrDate;
    ExerciseSessionRecord? latestPrev;
    for (final s in visibleSeries) {
      if (s.records.prWeight != null &&
          (bestPrWeight == null || s.records.prWeight! > bestPrWeight)) {
        bestPrWeight = s.records.prWeight;
        bestPrDate = s.records.prDate;
      }
      if (s.records.previousSession != null &&
          (latestPrev == null ||
              s.records.previousSession!.timestamp.isAfter(latestPrev.timestamp))) {
        latestPrev = s.records.previousSession;
      }
    }

    final isOverview = selectedSeriesId == null;
    final emptyMessage = config.key == 'self-weight'
        ? 'No bodyweight check-ins recorded yet.\nComplete a weekly check-in to plot your weight.'
        : 'No ${config.title.toLowerCase()} sets logged yet.\nLog workouts from the Streak tab to track gains.';

    return Container(
      decoration: BoxDecoration(
        color: _bgContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Accordion Header
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedKeys.remove(config.key);
                } else {
                  _expandedKeys.add(config.key);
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
                      config.icon,
                      color: config.accentColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          config.title,
                          style: const TextStyle(
                            color: _onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          config.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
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

          if (isExpanded)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _outlineVariant)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Legend Pills
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: config.series.map((s) {
                      final isSelected = selectedSeriesId == s.id;
                      final isDimmed = selectedSeriesId != null && !isSelected;
                      return GestureDetector(
                        onTap: () {
                          if (isSingle) return;
                          setState(() {
                            if (selectedSeriesId == s.id) {
                              _isolatedSeriesByCard[config.key] = null;
                            } else {
                              _isolatedSeriesByCard[config.key] = s.id;
                            }
                            _selectedPointByCard[config.key] = null;
                          });
                        },
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 120),
                          opacity: isDimmed ? 0.45 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? _bgContainerHigh
                                  : _bgContainerLow,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isSelected
                                    ? _onSurfaceVariant
                                    : _outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: s.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  s.name,
                                  style: TextStyle(
                                    color: isSelected
                                        ? _onSurface
                                        : _onSurfaceVariant,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 12),

                  // Chart Header Row + Weight/Volume metric toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        headerLabel,
                        style: TextStyle(
                          color: headerColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          if (!isSingle && selectedSeriesId != null) ...[
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _isolatedSeriesByCard[config.key] = null;
                                  _selectedPointByCard[config.key] = null;
                                });
                              },
                              child: const Text(
                                'Reset to all',
                                style: TextStyle(
                                  color: _brandOrange,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          if (!isSingle)
                            _MetricTogglePill(
                              isVolume: config.useVolume,
                              onChanged: (useVol) {
                                setState(() {
                                  _volumeModeByCard[config.key] = useVol;
                                  _selectedPointByCard[config.key] = null;
                                });
                              },
                            ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Interactive Line Chart Container (or Clean Empty State)
                  Container(
                    height: 184,
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _bgContainerLowest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _outlineVariant),
                    ),
                    child: hasChartData
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (details) {
                                  _handleChartTap(
                                    details.localPosition,
                                    Size(
                                      constraints.maxWidth,
                                      constraints.maxHeight,
                                    ),
                                    config,
                                  );
                                },
                                child: CustomPaint(
                                  size: Size(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  ),
                                  painter: _SmoothChartPainter(
                                    seriesList: config.series,
                                    weeks: _weeks,
                                    dateFormat: _pointDateFormat,
                                    maxY: config.maxY,
                                    isVolume: config.useVolume,
                                    selectedSeriesId: selectedSeriesId,
                                    selectedPoint: selectedPoint,
                                  ),
                                ),
                              );
                            },
                          )
                        : Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.insert_chart_outlined_rounded,
                                    color: _mutedOutline,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    emptyMessage,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: _onSurfaceVariant,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),

                  const SizedBox(height: 10),

                  // PR & Previous Benchmark Strip for muscle groups
                  if (!isSingle) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          bestPrWeight != null
                              ? 'PR: ${ExerciseSetEntry.formatNumber(bestPrWeight)} kg${bestPrDate != null ? ' (${_pointDateFormat.format(bestPrDate)})' : ''}'
                              : 'PR: —',
                          style: const TextStyle(
                            color: _brandOrange,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            latestPrev != null
                                ? 'Prev: ${latestPrev.topSet?.formatDisplay() ?? ''} (${_pointDateFormat.format(latestPrev.timestamp)})'
                                : 'Prev: —',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],

                  // 3-Column Metrics Summary Row
                  Container(
                    padding: const EdgeInsets.only(top: 10),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _outlineVariant)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                isSingle ? 'Metric' : 'Selected line',
                                style: const TextStyle(
                                  color: _onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                selectedName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: selectedColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: pointMatchesActive ? 2 : 1,
                          child: Column(
                            children: [
                              Text(
                                metricLabel,
                                style: const TextStyle(
                                  color: _onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pointReadout,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _onSurface,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              const Text(
                                'Current view',
                                style: TextStyle(
                                  color: _onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                viewLabel,
                                style: const TextStyle(
                                  color: _onSurface,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // View Mode Toggle (Overview | Isolate line) for Multi-Line Cards
                  if (!isSingle) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.only(top: 10),
                      decoration: const BoxDecoration(
                        border:
                            Border(top: BorderSide(color: _outlineVariant)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'View mode',
                            style: TextStyle(
                              color: _onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: _bgContainerLow,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: _outlineVariant),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _isolatedSeriesByCard[config.key] = null;
                                      _selectedPointByCard[config.key] = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isOverview
                                          ? _secondaryBlueContainer
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Overview',
                                      style: TextStyle(
                                        color: isOverview
                                            ? _secondaryBlueOnContainer
                                            : _onSurfaceVariant,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _isolatedSeriesByCard[config.key] ??=
                                          config.series.first.id;
                                      _selectedPointByCard[config.key] = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: !isOverview
                                          ? _secondaryBlueContainer
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Isolate line',
                                      style: TextStyle(
                                        color: !isOverview
                                            ? _secondaryBlueOnContainer
                                            : _onSurfaceVariant,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _handleChartTap(
    Offset tapPos,
    Size chartSize,
    MuscleGraphConfig config,
  ) {
    const padL = 32.0;
    const padR = 12.0;
    const padT = 16.0;
    const padB = 24.0;
    final plotW = math.max(1.0, chartSize.width - padL - padR);
    final plotH = math.max(1.0, chartSize.height - padT - padB);

    final activeSeriesId = _isolatedSeriesByCard[config.key];
    String? closestSeriesId;
    PlottedPoint? closestPoint;
    double minDist = double.infinity;

    for (final s in config.series) {
      if (s.points.isEmpty) continue;
      if (activeSeriesId != null && s.id != activeSeriesId) continue;

      for (final pt in s.points) {
        final x = padL + (pt.weekIndex / (_weeks.length - 1)) * plotW;
        final y = padT + plotH - (pt.value / config.maxY) * plotH;
        final dist = (Offset(x, y) - tapPos).distance;
        if (dist < minDist) {
          minDist = dist;
          closestSeriesId = s.id;
          closestPoint = pt;
        }
      }
    }

    if (closestSeriesId != null && closestPoint != null && minDist <= 36.0) {
      final selectedSeriesId = closestSeriesId;
      final selectedPoint = closestPoint;
      setState(() {
        if (config.series.length > 1) {
          _isolatedSeriesByCard[config.key] = selectedSeriesId;
        }
        _selectedPointByCard[config.key] = _SelectedPoint(
          seriesId: selectedSeriesId,
          point: selectedPoint,
        );
      });
    }
  }
}

class _MetricTogglePill extends StatelessWidget {
  final bool isVolume;
  final ValueChanged<bool> onChanged;

  const _MetricTogglePill({
    required this.isVolume,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: _StrengthGraphsScreenState._bgContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _StrengthGraphsScreenState._outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => onChanged(false),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: !isVolume
                    ? _StrengthGraphsScreenState._brandOrange
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Weight',
                style: TextStyle(
                  color: !isVolume
                      ? _StrengthGraphsScreenState._bgSurface
                      : _StrengthGraphsScreenState._onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: () => onChanged(true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isVolume
                    ? _StrengthGraphsScreenState._brandOrange
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Volume',
                style: TextStyle(
                  color: isVolume
                      ? _StrengthGraphsScreenState._bgSurface
                      : _StrengthGraphsScreenState._onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmoothChartPainter extends CustomPainter {
  final List<GraphSeries> seriesList;
  final List<String> weeks;
  final DateFormat dateFormat;
  final double maxY;
  final bool isVolume;
  final String? selectedSeriesId;
  final _SelectedPoint? selectedPoint;

  const _SmoothChartPainter({
    required this.seriesList,
    required this.weeks,
    required this.dateFormat,
    required this.maxY,
    required this.isVolume,
    required this.selectedSeriesId,
    required this.selectedPoint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 32.0;
    const padR = 12.0;
    const padT = 16.0;
    const padB = 24.0;
    final plotW = math.max(1.0, size.width - padL - padR);
    final plotH = math.max(1.0, size.height - padT - padB);

    // Grid lines & Y-axis labels
    final gridPaint = Paint()
      ..color = _StrengthGraphsScreenState._outlineVariant
      ..strokeWidth = 1;

    for (final ratio in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final val = (maxY * ratio).round();
      final y = padT + plotH - (val / maxY) * plotH;
      _drawDashedLine(
        canvas,
        Offset(padL, y),
        Offset(size.width - padR, y),
        gridPaint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: '$val',
          style: const TextStyle(
            color: _StrengthGraphsScreenState._mutedOutline,
            fontSize: 9,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    // X-axis W1–W8 labels
    for (int i = 0; i < weeks.length; i++) {
      final x = padL + (i / (weeks.length - 1)) * plotW;
      final tp = TextPainter(
        text: TextSpan(
          text: weeks[i],
          style: const TextStyle(
            color: _StrengthGraphsScreenState._mutedOutline,
            fontSize: 9,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - tp.height - 2));
    }

    // Draw curves & dots positioned strictly on each point's real calendar weekIndex
    for (final s in seriesList) {
      if (s.points.isEmpty) continue;
      final isSelected = selectedSeriesId == s.id;
      final isDimmed = selectedSeriesId != null && !isSelected;
      final alpha = isDimmed ? 0.14 : 1.0;

      final coords = <({Offset offset, PlottedPoint dataPoint})>[];
      for (final pt in s.points) {
        final x = padL + (pt.weekIndex / (weeks.length - 1)) * plotW;
        final y = padT + plotH - (pt.value / maxY) * plotH;
        coords.add((offset: Offset(x, y), dataPoint: pt));
      }

      if (coords.length > 1) {
        final path = Path()..moveTo(coords.first.offset.dx, coords.first.offset.dy);
        for (int i = 0; i < coords.length - 1; i++) {
          final p0 = coords[i].offset;
          final p1 = coords[i + 1].offset;
          final cx = (p0.dx + p1.dx) / 2;
          path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
        }

        final linePaint = Paint()
          ..color = s.color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 3.0 : 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, linePaint);
      }

      final dotFill = Paint()
        ..color = s.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill;
      final dotStroke = Paint()
        ..color = _StrengthGraphsScreenState._bgSurface.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;

      for (int i = 0; i < coords.length; i++) {
        final c = coords[i];
        final isPointTarget = selectedPoint != null &&
            selectedPoint!.seriesId == s.id &&
            selectedPoint!.point.weekIndex == c.dataPoint.weekIndex;
        final r = isPointTarget ? 4.8 : (isSelected ? 4.0 : 3.2);
        canvas.drawCircle(c.offset, r, dotFill);
        canvas.drawCircle(c.offset, r, dotStroke);

        if (isPointTarget ||
            (isSelected && i == coords.length - 1 && selectedPoint == null)) {
          final valStr =
              '${ExerciseSetEntry.formatNumber(c.dataPoint.value)} kg${isVolume ? ' vol' : ''}';
          final tooltipText = '$valStr • ${dateFormat.format(c.dataPoint.date)}';

          final labelTp = TextPainter(
            text: TextSpan(
              text: tooltipText,
              style: const TextStyle(
                color: _StrengthGraphsScreenState._onSurface,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();

          final pillW = labelTp.width + 10;
          final pillH = labelTp.height + 6;
          final pillX =
              (c.offset.dx - pillW / 2).clamp(2.0, size.width - pillW - 2);
          final pillY =
              (c.offset.dy - pillH - 8).clamp(2.0, size.height - padB - pillH);
          final pillRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(pillX, pillY, pillW, pillH),
            const Radius.circular(6),
          );

          canvas.drawRRect(
            pillRect,
            Paint()..color = _StrengthGraphsScreenState._bgContainerHigh,
          );
          canvas.drawRRect(
            pillRect,
            Paint()
              ..color = s.color.withValues(alpha: 0.75)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );
          labelTp.paint(canvas, Offset(pillX + 5, pillY + 3));
        }
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dashW = 3.0;
    const dashSpace = 3.0;
    double x = p1.dx;
    while (x < p2.dx) {
      final endX = math.min(x + dashW, p2.dx);
      canvas.drawLine(Offset(x, p1.dy), Offset(endX, p1.dy), paint);
      x += dashW + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothChartPainter oldDelegate) {
    return oldDelegate.selectedSeriesId != selectedSeriesId ||
        oldDelegate.selectedPoint != selectedPoint ||
        oldDelegate.seriesList != seriesList ||
        oldDelegate.isVolume != isVolume ||
        oldDelegate.maxY != maxY;
  }
}
