import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/workout_entry.dart';
import '../../models/weekly_checkin.dart';
import '../../services/database_service.dart';
import '../../services/photo_storage_service.dart';
import '../../services/streak_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final DatabaseService _db = DatabaseService();
  DateTime _selectedMonth = DateTime.now();
  Set<String> _completedDates = {};
  List<WorkoutEntry> _recentWorkouts = [];
  List<WeeklyCheckIn> _weeklyCheckIns = [];
  int _totalWorkoutsCount = 0;
  bool _loading = true;
  String? _loadedSignature;

  @override
  void initState() {
    super.initState();
    _loadHistoryData();
  }

  StreakService? _tryWatchStreak(BuildContext context) {
    try {
      return Provider.of<StreakService>(context);
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadHistoryData() async {
    setState(() => _loading = true);
    final dates = await _db.getCompletedDates();
    final count = await _db.getTotalWorkoutsCount();
    final recent = await _db.getAllWorkouts(limit: 20);
    final checkIns = await _db.getAllWeeklyCheckIns(limit: 20);

    if (mounted) {
      setState(() {
        _completedDates = dates;
        _totalWorkoutsCount = count;
        _recentWorkouts = recent;
        _weeklyCheckIns = checkIns;
        _loading = false;
      });
    }
  }

  void _previousMonth() {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final streakService = _tryWatchStreak(context);
    if (streakService != null) {
      final sig =
          '${_db.activeUserId}|${streakService.streakCount}|${streakService.isCompletedToday}|${streakService.checkIns.length}';
      if (_loadedSignature != sig && !_loading) {
        _loadedSignature = sig;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadHistoryData();
        });
      }
      _loadedSignature ??= sig;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadHistoryData,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryAccent))
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                // Top Summary Stat Cards
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Total Logged',
                        value: '$_totalWorkoutsCount',
                        icon: Icons.fitness_center_rounded,
                        color: AppTheme.primaryAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Active Days',
                        value: '${_completedDates.length}',
                        icon: Icons.calendar_today_rounded,
                        color: const Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Monthly Calendar Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderSubtle, width: 1),
                  ),
                  child: Column(
                    children: [
                      // Month Navigator Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded,
                                color: AppTheme.textPrimary),
                            onPressed: _previousMonth,
                          ),
                          Text(
                            DateFormat('MMMM yyyy').format(_selectedMonth),
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded,
                                color: AppTheme.textPrimary),
                            onPressed: _nextMonth,
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Weekday Labels
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((day) {
                          return SizedBox(
                            width: 36,
                            child: Center(
                              child: Text(
                                day,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 8),

                      // Calendar Grid
                      _buildMonthGrid(),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Weekly Check-Ins Section
                if (_weeklyCheckIns.isNotEmpty) ...[
                  const Text(
                    'Weekly Check-Ins',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._weeklyCheckIns
                      .map((checkIn) => _WeeklyCheckInItem(checkIn: checkIn)),
                  const SizedBox(height: 20),
                ],

                // Recent Workout Entries
                const Text(
                  'Recent Activity',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 12),

                if (_recentWorkouts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: Text(
                        'No workouts recorded yet.\nLog your first session on the Home screen!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                      ),
                    ),
                  )
                else
                  ..._recentWorkouts.map((entry) => _RecentWorkoutItem(entry: entry)),

                const SizedBox(height: 40),
              ],
            ),
    );
  }

  Widget _buildMonthGrid() {
    final firstDayOfMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final daysInMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;

    // 1 = Monday, 7 = Sunday
    final startingWeekday = firstDayOfMonth.weekday;
    final totalCells = ((startingWeekday - 1) + daysInMonth + 6) ~/ 7 * 7;

    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final dayNumber = index - (startingWeekday - 2);

        if (dayNumber < 1 || dayNumber > daysInMonth) {
          return const SizedBox.shrink();
        }

        final cellDate =
            DateTime(_selectedMonth.year, _selectedMonth.month, dayNumber);
        final dateStr = DateFormat('yyyy-MM-dd').format(cellDate);
        final isCompleted = _completedDates.contains(dateStr);
        final isToday = (dateStr == todayStr);

        return Container(
          decoration: BoxDecoration(
            color: isCompleted
                ? AppTheme.primaryAccent // Highlight completed workout days in #FF6B00
                : (isToday ? AppTheme.surfaceCardElevated : Colors.transparent),
            shape: BoxShape.circle,
            border: Border.all(
              color: isCompleted
                  ? AppTheme.primaryAccent
                  : (isToday ? AppTheme.primaryAccent : AppTheme.borderSubtle),
              width: isToday ? 2 : 1,
            ),
          ),
          child: Center(
            child: Text(
              '$dayNumber',
              style: TextStyle(
                color: isCompleted
                    ? Colors.white
                    : (isToday ? AppTheme.primaryAccent : AppTheme.textPrimary),
                fontSize: 12,
                fontWeight: isCompleted || isToday
                    ? FontWeight.w800
                    : FontWeight.w500,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentWorkoutItem extends StatelessWidget {
  final WorkoutEntry entry;

  const _RecentWorkoutItem({required this.entry});

  @override
  Widget build(BuildContext context) {
    Color badgeColor = AppTheme.primaryAccent;
    IconData badgeIcon = Icons.fitness_center_rounded;

    switch (entry.category) {
      case WorkoutCategory.chestTriceps:
        badgeColor = const Color(0xFFFF6B00);
        badgeIcon = Icons.fitness_center_rounded;
        break;
      case WorkoutCategory.backBiceps:
        badgeColor = const Color(0xFF3B82F6);
        badgeIcon = Icons.accessibility_new_rounded;
        break;
      case WorkoutCategory.shoulderCardio:
        badgeColor = const Color(0xFFEF4444);
        badgeIcon = Icons.directions_run_rounded;
        break;
      case WorkoutCategory.legsForearms:
        badgeColor = const Color(0xFF10B981);
        badgeIcon = Icons.directions_walk_rounded;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(badgeIcon, color: badgeColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.category.displayName,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('EEE, MMM d, yyyy • h:mm a')
                      .format(entry.timestamp),
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
                if (entry.notes != null && entry.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    entry.notes!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0x2210B981),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Logged',
              style: TextStyle(
                color: Color(0xFF10B981),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyCheckInItem extends StatelessWidget {
  final WeeklyCheckIn checkIn;

  const _WeeklyCheckInItem({required this.checkIn});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderHighlight, width: 1),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 50,
              height: 50,
              child: PhotoStorageService.buildPhotoWidget(
                checkIn.bodyPhotoPath,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  checkIn.formattedWeight,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('EEE, MMM d, yyyy').format(checkIn.timestamp),
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accentSubtle,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              checkIn.weightSourceLabel,
              style: const TextStyle(
                color: AppTheme.primaryAccent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
