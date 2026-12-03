import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../services/streak_service.dart';

class GraphSeries {
  final String id;
  final String name;
  final Color color;
  final List<double> data;

  const GraphSeries({
    required this.id,
    required this.name,
    required this.color,
    required this.data,
  });

  GraphSeries copyWithLastValue(double value) {
    final updated = List<double>.from(data);
    if (updated.isNotEmpty) {
      updated[updated.length - 1] = value;
    }
    return GraphSeries(
      id: id,
      name: name,
      color: color,
      data: updated,
    );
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
  final String week;
  final double value;

  const _SelectedPoint({
    required this.seriesId,
    required this.week,
    required this.value,
  });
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

  static const List<String> _weeks = ['W1', 'W2', 'W3', 'W4', 'W5', 'W6', 'W7', 'W8'];

  final Set<String> _expandedKeys = {'self-weight', 'chest'};
  final Map<String, String?> _isolatedSeriesByCard = {};
  final Map<String, _SelectedPoint?> _selectedPointByCard = {};
  Map<String, double> _liveExerciseLatestWeights = {};

  @override
  void initState() {
    super.initState();
    _loadLiveLoggedWeights();
  }

  Future<void> _loadLiveLoggedWeights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final merged = <String, double>{};
      for (final category in WorkoutCategory.values) {
        final raw = prefs.getString('reprage_logged_sets_${category.id}');
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          decoded.forEach((exId, value) {
            if (value is List) {
              final nums = value
                  .map((e) => double.tryParse(e.toString().trim()))
                  .whereType<double>()
                  .toList();
              if (nums.isNotEmpty) {
                merged[exId] = nums.reduce(math.max);
              }
            }
          });
        }
      }
      if (mounted) {
        setState(() => _liveExerciseLatestWeights = merged);
      }
    } catch (_) {}
  }

  List<MuscleGraphConfig> _buildConfigs(StreakService streakService) {
    final latestWeightKg = streakService.latestCheckIn?.weightInKg;

    List<GraphSeries> withLive(List<GraphSeries> base) {
      return base.map((s) {
        final liveVal = _liveExerciseLatestWeights[s.id];
        return liveVal != null ? s.copyWithLastValue(liveVal) : s;
      }).toList();
    }

    final selfWeightSeries = GraphSeries(
      id: 'bodyweight',
      name: 'Self Weight',
      color: _brandEmerald,
      data: [75.4, 74.8, 74.2, 73.9, 73.5, 73.1, 72.8, latestWeightKg ?? 72.4],
    );

    return [
      MuscleGraphConfig(
        key: 'self-weight',
        title: 'Self Weight',
        subtitle: 'Bodyweight trend • Single line',
        unit: 'Bodyweight (kg)',
        icon: Icons.monitor_weight_rounded,
        accentColor: _brandEmerald,
        maxY: math.max(100, ((latestWeightKg ?? 75) * 1.2).ceilToDouble()),
        series: [selfWeightSeries],
      ),
      MuscleGraphConfig(
        key: 'chest',
        title: 'Chest',
        subtitle: 'Flat press • Incline press • Lower chest • Chest flys',
        unit: 'Weight (kg)',
        icon: Icons.fitness_center_rounded,
        accentColor: _brandOrange,
        maxY: 100,
        series: withLive(const [
          GraphSeries(
            id: 'flat-press',
            name: 'Flat press',
            color: _brandEmerald,
            data: [55, 57.5, 60, 65, 67.5, 72.5, 77.5, 85],
          ),
          GraphSeries(
            id: 'incline-press',
            name: 'Incline press',
            color: _brandBlue,
            data: [45, 50, 52.5, 57.5, 55, 62.5, 67.5, 72.5],
          ),
          GraphSeries(
            id: 'lower-chest',
            name: 'Lower chest',
            color: _brandOrange,
            data: [40, 42.5, 45, 47.5, 50, 52.5, 55, 60],
          ),
          GraphSeries(
            id: 'chest-flys',
            name: 'Chest flys',
            color: _brandCrimson,
            data: [20, 22.5, 22.5, 25, 27.5, 30, 32.5, 35],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'triceps',
        title: 'Triceps',
        subtitle: 'Pushdowns • Kickbacks • Overhead extension • Dips',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandOrange,
        maxY: 80,
        series: withLive(const [
          GraphSeries(
            id: 'pushdowns',
            name: 'Pushdowns',
            color: _brandBlue,
            data: [22.5, 25, 27.5, 27.5, 30, 32.5, 35, 37.5],
          ),
          GraphSeries(
            id: 'kickbacks',
            name: 'Kickbacks',
            color: _brandEmerald,
            data: [10, 10, 12, 12, 14, 14, 15, 16],
          ),
          GraphSeries(
            id: 'overhead-extension',
            name: 'Overhead extension',
            color: _brandOrange,
            data: [20, 22.5, 25, 25, 27.5, 30, 32.5, 35],
          ),
          GraphSeries(
            id: 'tricep-dips',
            name: 'Dips',
            color: _brandCrimson,
            data: [45, 47.5, 50, 52.5, 55, 57.5, 60, 65],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'back',
        title: 'Back',
        subtitle: 'Deadlift • Rowing • Lat pulldown • Single-arm DB row',
        unit: 'Weight (kg)',
        icon: Icons.accessibility_new_rounded,
        accentColor: _brandBlue,
        maxY: 160,
        series: withLive(const [
          GraphSeries(
            id: 'deadlift',
            name: 'Deadlift',
            color: _brandCrimson,
            data: [95, 100, 105, 110, 115, 120, 127.5, 135],
          ),
          GraphSeries(
            id: 'rowing',
            name: 'Rowing',
            color: _brandEmerald,
            data: [60, 65, 67.5, 70, 75, 80, 82.5, 87.5],
          ),
          GraphSeries(
            id: 'lat-pulldown',
            name: 'Lat pulldown',
            color: _brandBlue,
            data: [50, 55, 55, 60, 65, 67.5, 70, 75],
          ),
          GraphSeries(
            id: 'single-arm-db-row',
            name: 'Single-arm DB row',
            color: _brandOrange,
            data: [22, 24, 26, 28, 30, 32, 34, 36],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'biceps',
        title: 'Biceps',
        subtitle: 'Bicep curls • Hammer curls • Concentration curls',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandBlue,
        maxY: 60,
        series: withLive(const [
          GraphSeries(
            id: 'bicep-curls',
            name: 'Bicep curls',
            color: _brandBlue,
            data: [20, 22.5, 25, 25, 27.5, 30, 32.5, 35],
          ),
          GraphSeries(
            id: 'hammer-curls',
            name: 'Hammer curls',
            color: _brandEmerald,
            data: [14, 14, 16, 16, 18, 18, 20, 22],
          ),
          GraphSeries(
            id: 'concentration-curls',
            name: 'Concentration curls',
            color: _brandOrange,
            data: [10, 12, 12, 14, 14, 15, 16, 17.5],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'shoulders',
        title: 'Shoulders',
        subtitle: 'Shoulder press • Lateral raises • Rear flys • Upright row • Face pulls • Dips',
        unit: 'Weight (kg)',
        icon: Icons.bolt_rounded,
        accentColor: _brandCrimson,
        maxY: 80,
        series: withLive(const [
          GraphSeries(
            id: 'shoulder-press',
            name: 'Shoulder press',
            color: _brandBlue,
            data: [32, 34, 36, 36, 40, 42, 44, 48],
          ),
          GraphSeries(
            id: 'lateral-raises',
            name: 'Lateral raises',
            color: _brandEmerald,
            data: [10, 10, 12, 12, 14, 14, 16, 18],
          ),
          GraphSeries(
            id: 'rear-flys',
            name: 'Rear flys',
            color: _brandPurple,
            data: [10, 12, 12, 14, 14, 16, 16, 18],
          ),
          GraphSeries(
            id: 'upright-row',
            name: 'Upright row',
            color: _brandCyan,
            data: [25, 27.5, 27.5, 30, 32.5, 35, 37.5, 40],
          ),
          GraphSeries(
            id: 'face-pulls',
            name: 'Face pulls',
            color: _brandCrimson,
            data: [22.5, 25, 25, 27.5, 30, 32.5, 35, 37.5],
          ),
          GraphSeries(
            id: 'shoulder-dips',
            name: 'Dips',
            color: _brandOrange,
            data: [45, 47.5, 50, 52.5, 55, 57.5, 60, 62.5],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'legs',
        title: 'Legs',
        subtitle: 'Weighted squats • Leg press (wide, narrow, high) • Calf raises',
        unit: 'Weight (kg)',
        icon: Icons.directions_walk_rounded,
        accentColor: _brandEmerald,
        maxY: 200,
        series: withLive(const [
          GraphSeries(
            id: 'weighted-squats',
            name: 'Weighted squats',
            color: _brandBlue,
            data: [85, 90, 95, 100, 105, 110, 115, 125],
          ),
          GraphSeries(
            id: 'leg-press-wide',
            name: 'Leg press (wide)',
            color: _brandOrange,
            data: [120, 130, 135, 140, 150, 155, 160, 175],
          ),
          GraphSeries(
            id: 'leg-press-narrow',
            name: 'Leg press (narrow)',
            color: _brandEmerald,
            data: [110, 115, 120, 125, 135, 140, 150, 160],
          ),
          GraphSeries(
            id: 'leg-press-high',
            name: 'Leg press (high)',
            color: _brandPurple,
            data: [115, 125, 130, 135, 145, 150, 155, 165],
          ),
          GraphSeries(
            id: 'calf-raises',
            name: 'Calf raises',
            color: _brandCyan,
            data: [50, 55, 60, 65, 70, 75, 80, 90],
          ),
        ]),
      ),
      MuscleGraphConfig(
        key: 'forearms',
        title: 'Forearms',
        subtitle: 'Palm-down wrist curls • Reverse curls',
        unit: 'Weight (kg)',
        icon: Icons.pan_tool_rounded,
        accentColor: _brandEmerald,
        maxY: 50,
        series: withLive(const [
          GraphSeries(
            id: 'palm-down-wrist-curls',
            name: 'Palm-down wrist curls',
            color: _brandEmerald,
            data: [12, 12, 14, 15, 16, 17.5, 18, 20],
          ),
          GraphSeries(
            id: 'reverse-curls',
            name: 'Reverse curls',
            color: _brandBlue,
            data: [15, 17.5, 17.5, 20, 22.5, 22.5, 25, 27.5],
          ),
        ]),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final streakService = context.watch<StreakService>();
    final configs = _buildConfigs(streakService);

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
                          'Expand a muscle • Tap a line to isolate',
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
                  child: const Text(
                    '8 Wks',
                    style: TextStyle(
                      color: _brandEmerald,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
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

    final peakVal = activeSeries != null
        ? activeSeries.data.reduce(math.max)
        : config.series
            .expand((s) => s.data)
            .fold<double>(0, (prev, val) => math.max(prev, val));

    final latestSingleVal = isSingle ? config.series.first.data.last : 0.0;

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
        (isSingle || selectedPoint.seriesId == selectedSeriesId);
    final pointReadout = pointMatchesActive
        ? '${selectedPoint.week} • ${selectedPoint.value.toStringAsFixed(1)} kg'
        : (isSingle
            ? '${latestSingleVal.toStringAsFixed(1)} kg'
            : '${peakVal.toStringAsFixed(1)} kg');
    final metricLabel = pointMatchesActive
        ? 'Point value'
        : (isSingle ? 'Latest weight' : 'Peak weight');

    final isOverview = selectedSeriesId == null;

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

                  // Interactive Line Chart Container
                  Container(
                    height: 184,
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _bgContainerLowest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _outlineVariant),
                    ),
                    child: LayoutBuilder(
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
                              maxY: config.maxY,
                              selectedSeriesId: selectedSeriesId,
                              selectedPoint: selectedPoint,
                            ),
                          ),
                        );
                      },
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
                                style: const TextStyle(
                                  color: _onSurface,
                                  fontSize: 13,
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

    String? closestSeriesId;
    int closestWeekIdx = 0;
    double minDist = double.infinity;

    for (final s in config.series) {
      for (int i = 0; i < s.data.length; i++) {
        final x = padL + (i / (_weeks.length - 1)) * plotW;
        final y = padT + plotH - (s.data[i] / config.maxY) * plotH;
        final dist = (Offset(x, y) - tapPos).distance;
        if (dist < minDist) {
          minDist = dist;
          closestSeriesId = s.id;
          closestWeekIdx = i;
        }
      }
    }

    if (closestSeriesId != null && minDist <= 32.0) {
      final chosen =
          config.series.firstWhere((s) => s.id == closestSeriesId);
      setState(() {
        if (config.series.length > 1) {
          _isolatedSeriesByCard[config.key] = chosen.id;
        }
        _selectedPointByCard[config.key] = _SelectedPoint(
          seriesId: chosen.id,
          week: _weeks[closestWeekIdx],
          value: chosen.data[closestWeekIdx],
        );
      });
    }
  }
}

class _SmoothChartPainter extends CustomPainter {
  final List<GraphSeries> seriesList;
  final List<String> weeks;
  final double maxY;
  final String? selectedSeriesId;
  final _SelectedPoint? selectedPoint;

  const _SmoothChartPainter({
    required this.seriesList,
    required this.weeks,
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

    // X-axis week labels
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

    // Draw smooth cubic curves & data dots
    for (final s in seriesList) {
      final isSelected = selectedSeriesId == s.id;
      final isDimmed = selectedSeriesId != null && !isSelected;
      final alpha = isDimmed ? 0.14 : 1.0;

      final pts = <Offset>[];
      for (int i = 0; i < s.data.length; i++) {
        final x = padL + (i / (weeks.length - 1)) * plotW;
        final y = padT + plotH - (s.data[i] / maxY) * plotH;
        pts.add(Offset(x, y));
      }

      if (pts.isEmpty) continue;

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

      final dotFill = Paint()
        ..color = s.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill;
      final dotStroke = Paint()
        ..color = _StrengthGraphsScreenState._bgSurface.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;

      for (int i = 0; i < pts.length; i++) {
        final pt = pts[i];
        final r = isSelected ? 4.0 : 2.8;
        canvas.drawCircle(pt, r, dotFill);
        canvas.drawCircle(pt, r, dotStroke);

        final isPointTarget = selectedPoint != null &&
            selectedPoint!.seriesId == s.id &&
            selectedPoint!.week == weeks[i];
        if (isSelected && (i == pts.length - 1 || isPointTarget)) {
          final labelTp = TextPainter(
            text: TextSpan(
              text: s.data[i].toStringAsFixed(1),
              style: const TextStyle(
                color: _StrengthGraphsScreenState._onSurface,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          labelTp.paint(
            canvas,
            Offset(pt.dx - labelTp.width / 2, pt.dy - labelTp.height - 6),
          );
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
