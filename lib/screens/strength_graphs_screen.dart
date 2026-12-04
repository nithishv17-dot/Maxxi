import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../services/database_service.dart';
import '../services/streak_service.dart';

class GraphSeries {
  final String id;
  final String name;
  final Color color;
  final List<double> data;
  final List<DateTime?> dates;

  const GraphSeries({
    required this.id,
    required this.name,
    required this.color,
    required this.data,
    this.dates = const [],
  });

  DateTime? dateAt(int index) {
    if (index < 0 || index >= dates.length) return null;
    return dates[index];
  }
}

class MuscleGraphConfig {
  final String key;
  final String title;
  final String subtitle;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final double maxY;
  final List<GraphSeries> series;

  const MuscleGraphConfig({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.unit,
    required this.icon,
    required this.accentColor,
    required this.maxY,
    required this.series,
  });
}

class _SelectedPoint {
  final String seriesId;
  final String weekLabel;
  final DateTime? date;
  final double value;

  const _SelectedPoint({
    required this.seriesId,
    required this.weekLabel,
    required this.date,
    required this.value,
  });

  String formattedReadout(DateFormat dateFormat) {
    final valStr = '${value.toStringAsFixed(1)} kg';
    if (date != null) {
      return '$weekLabel (${dateFormat.format(date!)}) • $valStr';
    }
    return '$weekLabel • $valStr';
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

  static const List<String> _weeks = [
    'W1',
    'W2',
    'W3',
    'W4',
    'W5',
    'W6',
    'W7',
    'W8',
  ];
  static final DateFormat _pointDateFormat = DateFormat('dd MMM yyyy');

  final Set<String> _expandedKeys = {'self-weight', 'chest'};
  final Map<String, String?> _isolatedSeriesByCard = {};
  final Map<String, _SelectedPoint?> _selectedPointByCard = {};
  Map<String, List<double>> _liveExerciseSeriesWeights = {};
  Map<String, List<DateTime?>> _liveExerciseSeriesDates = {};
  String? _loadedUserScope;
  String? _loadedStateSignature;

  @override
  void initState() {
    super.initState();
    _loadLiveLoggedWeights();
  }

  Future<void> _loadLiveLoggedWeights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final db = DatabaseService();
      final userScope = db.activeUserId;
      final workouts = await db.getAllWorkouts(limit: 50);

      final latestWorkoutDateByCategory = <String, DateTime>{};
      for (final w in workouts) {
        latestWorkoutDateByCategory.putIfAbsent(w.category.id, () => w.timestamp);
      }

      final loadedWeights = <String, List<double>>{};
      final loadedDates = <String, List<DateTime?>>{};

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

        final raw = prefs.getString(scopedSetsKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          decoded.forEach((exId, value) {
            if (value is List) {
              final nums = value
                  .map((e) => double.tryParse(e.toString().trim()))
                  .whereType<double>()
                  .toList();
              if (nums.isNotEmpty) {
                final sliced =
                    nums.length > 8 ? nums.sublist(nums.length - 8) : nums;
                final fallbackDate = perExerciseDate[exId] ??
                    latestWorkoutDateByCategory[category.id];
                loadedWeights[exId] = sliced;
                loadedDates[exId] =
                    List<DateTime?>.filled(sliced.length, fallbackDate);
              }
            }
          });
        }
      }

      if (mounted) {
        setState(() {
          _loadedUserScope = userScope;
          _liveExerciseSeriesWeights = loadedWeights;
          _liveExerciseSeriesDates = loadedDates;
        });
      }
    } catch (_) {}
  }

  double _computeMaxY(List<GraphSeries> seriesList, {double defaultMax = 100}) {
    double highest = 0;
    for (final s in seriesList) {
      for (final val in s.data) {
        if (val > highest) highest = val;
      }
    }
    if (highest <= 0) return defaultMax;
    final padded = (highest * 1.25).ceilToDouble();
    final rounded = ((padded / 10).ceil() * 10).toDouble();
    return math.max(defaultMax, rounded);
  }

  List<MuscleGraphConfig> _buildConfigs(StreakService streakService) {
    // Chronological bodyweight entries from the signed-in user's real check-ins only
    final allCheckIns = streakService.checkIns.reversed.toList();
    final recentCheckIns = allCheckIns.length > 8
        ? allCheckIns.sublist(allCheckIns.length - 8)
        : allCheckIns;
    final selfWeightPoints =
        recentCheckIns.map((c) => c.weightInKg).toList();
    final selfWeightDates =
        recentCheckIns.map<DateTime?>((c) => c.timestamp).toList();

    List<GraphSeries> buildSeries(
      List<({String id, String name, Color color})> defs,
    ) {
      return defs
          .map(
            (d) => GraphSeries(
              id: d.id,
              name: d.name,
              color: d.color,
              data: List<double>.unmodifiable(
                _liveExerciseSeriesWeights[d.id] ?? const [],
              ),
              dates: List<DateTime?>.unmodifiable(
                _liveExerciseSeriesDates[d.id] ?? const [],
              ),
            ),
          )
          .toList();
    }

    final selfWeightSeries = GraphSeries(
      id: 'bodyweight',
      name: 'Self Weight',
      color: _brandEmerald,
      data: selfWeightPoints,
      dates: selfWeightDates,
    );

    final chestSeries = buildSeries(const [
      (id: 'flat-press', name: 'Flat press', color: _brandEmerald),
      (id: 'incline-press', name: 'Incline press', color: _brandBlue),
      (id: 'lower-chest', name: 'Lower chest', color: _brandOrange),
      (id: 'chest-flys', name: 'Chest flys', color: _brandCrimson),
    ]);

    final tricepSeries = buildSeries(const [
      (id: 'pushdowns', name: 'Pushdowns', color: _brandBlue),
      (id: 'kickbacks', name: 'Kickbacks', color: _brandEmerald),
      (id: 'overhead-extension', name: 'Overhead extension', color: _brandOrange),
      (id: 'tricep-dips', name: 'Dips', color: _brandCrimson),
    ]);

    final backSeries = buildSeries(const [
      (id: 'deadlift', name: 'Deadlift', color: _brandCrimson),
      (id: 'rowing', name: 'Rowing', color: _brandEmerald),
      (id: 'lat-pulldown', name: 'Lat pulldown', color: _brandBlue),
      (id: 'single-arm-db-row', name: 'Single-arm DB row', color: _brandOrange),
    ]);

    final bicepSeries = buildSeries(const [
      (id: 'bicep-curls', name: 'Bicep curls', color: _brandBlue),
      (id: 'hammer-curls', name: 'Hammer curls', color: _brandEmerald),
      (id: 'concentration-curls', name: 'Concentration curls', color: _brandOrange),
    ]);

    final shoulderSeries = buildSeries(const [
      (id: 'shoulder-press', name: 'Shoulder press', color: _brandBlue),
      (id: 'lateral-raises', name: 'Lateral raises', color: _brandEmerald),
      (id: 'rear-flys', name: 'Rear flys', color: _brandPurple),
      (id: 'upright-row', name: 'Upright row', color: _brandCyan),
      (id: 'face-pulls', name: 'Face pulls', color: _brandCrimson),
      (id: 'shoulder-dips', name: 'Dips', color: _brandOrange),
    ]);

    final legSeries = buildSeries(const [
      (id: 'weighted-squats', name: 'Weighted squats', color: _brandBlue),
      (id: 'leg-press-wide', name: 'Leg press (wide)', color: _brandOrange),
      (id: 'leg-press-narrow', name: 'Leg press (narrow)', color: _brandEmerald),
      (id: 'leg-press-high', name: 'Leg press (high)', color: _brandPurple),
      (id: 'calf-raises', name: 'Calf raises', color: _brandCyan),
    ]);

    final forearmSeries = buildSeries(const [
      (id: 'palm-down-wrist-curls', name: 'Palm-down wrist curls', color: _brandEmerald),
      (id: 'reverse-curls', name: 'Reverse curls', color: _brandBlue),
    ]);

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
        unit: 'Weight (kg)',
        icon: Icons.fitness_center_rounded,
        accentColor: _brandOrange,
        maxY: _computeMaxY(chestSeries, defaultMax: 100),
        series: chestSeries,
      ),
      MuscleGraphConfig(
        key: 'triceps',
        title: 'Triceps',
        subtitle: 'Pushdowns • Kickbacks • Overhead extension • Dips',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandOrange,
        maxY: _computeMaxY(tricepSeries, defaultMax: 80),
        series: tricepSeries,
      ),
      MuscleGraphConfig(
        key: 'back',
        title: 'Back',
        subtitle: 'Deadlift • Rowing • Lat pulldown • Single-arm DB row',
        unit: 'Weight (kg)',
        icon: Icons.accessibility_new_rounded,
        accentColor: _brandBlue,
        maxY: _computeMaxY(backSeries, defaultMax: 160),
        series: backSeries,
      ),
      MuscleGraphConfig(
        key: 'biceps',
        title: 'Biceps',
        subtitle: 'Bicep curls • Hammer curls • Concentration curls',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandBlue,
        maxY: _computeMaxY(bicepSeries, defaultMax: 60),
        series: bicepSeries,
      ),
      MuscleGraphConfig(
        key: 'shoulders',
        title: 'Shoulders',
        subtitle:
            'Shoulder press • Lateral raises • Rear flys • Upright row • Face pulls • Dips',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandCrimson,
        maxY: _computeMaxY(shoulderSeries, defaultMax: 80),
        series: shoulderSeries,
      ),
      MuscleGraphConfig(
        key: 'legs',
        title: 'Legs',
        subtitle: 'Weighted squats • Leg press (wide, narrow, high) • Calf raises',
        unit: 'Weight (kg)',
        icon: Icons.directions_walk_rounded,
        accentColor: _brandEmerald,
        maxY: _computeMaxY(legSeries, defaultMax: 200),
        series: legSeries,
      ),
      MuscleGraphConfig(
        key: 'forearms',
        title: 'Forearms',
        subtitle: 'Palm-down wrist curls • Reverse curls',
        unit: 'Weight (kg)',
        icon: Icons.pan_tool_rounded,
        accentColor: _brandEmerald,
        maxY: _computeMaxY(forearmSeries, defaultMax: 50),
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
          _loadLiveLoggedWeights();
        }
      });
    }

    final configs = _buildConfigs(streakService);
    final totalLoggedSeries = configs
        .expand((c) => c.series)
        .where((s) => s.data.isNotEmpty)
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
    final visiblePoints = visibleSeries.expand((s) => s.data).toList();
    final hasChartData = visiblePoints.isNotEmpty;

    final peakVal = visiblePoints.isNotEmpty
        ? visiblePoints.reduce(math.max)
        : 0.0;

    final latestSingleVal =
        isSingle && config.series.first.data.isNotEmpty
            ? config.series.first.data.last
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
        ? selectedPoint.formattedReadout(_pointDateFormat)
        : (isSingle
            ? (hasChartData ? '${latestSingleVal.toStringAsFixed(1)} kg' : '0.0 kg')
            : '${peakVal.toStringAsFixed(1)} kg');
    final metricLabel = pointMatchesActive
        ? 'Point value'
        : (isSingle ? 'Latest weight' : 'Peak weight');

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

                  // Chart Header Row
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
                      if (!isSingle && selectedSeriesId != null)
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
    int closestIdx = 0;
    double minDist = double.infinity;

    for (final s in config.series) {
      if (s.data.isEmpty) continue;
      if (activeSeriesId != null && s.id != activeSeriesId) continue;

      final len = math.min(s.data.length, _weeks.length);
      for (int i = 0; i < len; i++) {
        final x = padL + (i / (_weeks.length - 1)) * plotW;
        final y = padT + plotH - (s.data[i] / config.maxY) * plotH;
        final dist = (Offset(x, y) - tapPos).distance;
        if (dist < minDist) {
          minDist = dist;
          closestSeriesId = s.id;
          closestIdx = i;
        }
      }
    }

    if (closestSeriesId != null && minDist <= 36.0) {
      final chosen =
          config.series.firstWhere((s) => s.id == closestSeriesId);
      setState(() {
        if (config.series.length > 1) {
          _isolatedSeriesByCard[config.key] = chosen.id;
        }
        _selectedPointByCard[config.key] = _SelectedPoint(
          seriesId: chosen.id,
          weekLabel: _weeks[closestIdx],
          date: chosen.dateAt(closestIdx),
          value: chosen.data[closestIdx],
        );
      });
    }
  }
}

class _SmoothChartPainter extends CustomPainter {
  final List<GraphSeries> seriesList;
  final List<String> weeks;
  final DateFormat dateFormat;
  final double maxY;
  final String? selectedSeriesId;
  final _SelectedPoint? selectedPoint;

  const _SmoothChartPainter({
    required this.seriesList,
    required this.weeks,
    required this.dateFormat,
    required this.maxY,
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

    // Draw smooth cubic curves & data dots for series that have recorded points
    for (final s in seriesList) {
      if (s.data.isEmpty) continue;
      final isSelected = selectedSeriesId == s.id;
      final isDimmed = selectedSeriesId != null && !isSelected;
      final alpha = isDimmed ? 0.14 : 1.0;

      final pts = <Offset>[];
      final count = math.min(s.data.length, weeks.length);
      for (int i = 0; i < count; i++) {
        final x = padL + (i / (weeks.length - 1)) * plotW;
        final y = padT + plotH - (s.data[i] / maxY) * plotH;
        pts.add(Offset(x, y));
      }

      if (pts.length > 1) {
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (int i = 0; i < pts.length - 1; i++) {
          final p0 = pts[i];
          final p1 = pts[i + 1];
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

      for (int i = 0; i < pts.length; i++) {
        final pt = pts[i];
        final isPointTarget = selectedPoint != null &&
            selectedPoint!.seriesId == s.id &&
            selectedPoint!.weekLabel == weeks[i];
        final r = isPointTarget ? 4.8 : (isSelected ? 4.0 : 3.0);
        canvas.drawCircle(pt, r, dotFill);
        canvas.drawCircle(pt, r, dotStroke);

        if (isPointTarget || (isSelected && i == pts.length - 1 && selectedPoint == null)) {
          final ptDate = s.dateAt(i);
          final tooltipText = ptDate != null
              ? '${s.data[i].toStringAsFixed(1)} kg • ${dateFormat.format(ptDate)}'
              : '${s.data[i].toStringAsFixed(1)} kg';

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
          final pillX = (pt.dx - pillW / 2).clamp(2.0, size.width - pillW - 2);
          final pillY = (pt.dy - pillH - 8).clamp(2.0, size.height - padB - pillH);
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
        oldDelegate.maxY != maxY;
  }
}
