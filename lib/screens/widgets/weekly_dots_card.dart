import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../services/database_service.dart';

class WeeklyDotsCard extends StatefulWidget {
  final bool isCompletedToday;

  const WeeklyDotsCard({
    super.key,
    required this.isCompletedToday,
  });

  @override
  State<WeeklyDotsCard> createState() => _WeeklyDotsCardState();
}

class _WeeklyDotsCardState extends State<WeeklyDotsCard> {
  final DatabaseService _db = DatabaseService();
  Set<String> _completedDates = {};

  @override
  void initState() {
    super.initState();
    _loadDates();
  }

  @override
  void didUpdateWidget(covariant WeeklyDotsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCompletedToday != widget.isCompletedToday) {
      _loadDates();
    }
  }

  Future<void> _loadDates() async {
    final dates = await _db.getCompletedDates();
    if (mounted) {
      setState(() {
        _completedDates = dates;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // Generate Monday..Sunday for the current week
    final currentWeekday = now.weekday; // 1 = Mon, 7 = Sun
    final monday = now.subtract(Duration(days: currentWeekday - 1));

    final weekDays = List.generate(7, (index) {
      return monday.add(Duration(days: index));
    });

    int completedCount = 0;
    for (var day in weekDays) {
      final str = DateFormat('yyyy-MM-dd').format(day);
      if (_completedDates.contains(str) ||
          (DateFormat('yyyy-MM-dd').format(now) == str &&
              widget.isCompletedToday)) {
        completedCount++;
      }
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Weekly Accountability',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.accentSubtle,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$completedCount/7 Done',
                  style: const TextStyle(
                    color: AppTheme.primaryAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: weekDays.map((day) {
              final dateStr = DateFormat('yyyy-MM-dd').format(day);
              final isToday = DateFormat('yyyy-MM-dd').format(now) == dateStr;
              final isCompleted = _completedDates.contains(dateStr) ||
                  (isToday && widget.isCompletedToday);
              final dayName = DateFormat('E').format(day)[0]; // M, T, W...

              return Column(
                children: [
                  Text(
                    dayName,
                    style: TextStyle(
                      color: isToday
                          ? AppTheme.primaryAccent
                          : AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? AppTheme.primaryAccent
                          : (isToday
                              ? AppTheme.surfaceCardElevated
                              : Colors.transparent),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isCompleted
                            ? AppTheme.primaryAccent
                            : (isToday
                                ? AppTheme.primaryAccent
                                : AppTheme.borderSubtle),
                        width: isToday ? 2 : 1.5,
                      ),
                    ),
                    child: Center(
                      child: isCompleted
                          ? const Icon(
                              Icons.check,
                              size: 18,
                              color: Colors.white,
                            )
                          : Text(
                              '${day.day}',
                              style: TextStyle(
                                color: isToday
                                    ? AppTheme.textPrimary
                                    : AppTheme.textMuted,
                                fontSize: 11,
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
