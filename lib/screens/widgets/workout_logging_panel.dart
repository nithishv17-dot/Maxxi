import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

class WorkoutLoggingPanel extends StatelessWidget {
  final bool isCompletedToday;
  final Function(WorkoutCategory category) onLogWorkout;

  const WorkoutLoggingPanel({
    super.key,
    required this.isCompletedToday,
    required this.onLogWorkout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        border: Border(
          top: BorderSide(color: AppTheme.borderSubtle, width: 1.5),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppTheme.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Log Today\'s Workout',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isCompletedToday
                        ? 'Completed for today! One completion per day.'
                        : 'Complete 1 split today to save your streak early.',
                    style: TextStyle(
                      color: isCompletedToday
                          ? const Color(0xFF10B981)
                          : AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              if (isCompletedToday)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0x2210B981),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle,
                          color: Color(0xFF10B981), size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Done (1/1)',
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // 4 Clean Workout Split Buttons (Locked once single daily completion is done)
          Opacity(
            opacity: isCompletedToday ? 0.45 : 1.0,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _WorkoutCategoryButton(
                        category: WorkoutCategory.chestTriceps,
                        title: 'Chest & Triceps',
                        subtitle: isCompletedToday ? 'Completed today' : 'Push & Press',
                        icon: Icons.fitness_center_rounded,
                        accentColor: const Color(0xFFF97316),
                        onTap: isCompletedToday
                            ? null
                            : () => onLogWorkout(WorkoutCategory.chestTriceps),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _WorkoutCategoryButton(
                        category: WorkoutCategory.backBiceps,
                        title: 'Back & Biceps',
                        subtitle: isCompletedToday ? 'Completed today' : 'Pull & Rows',
                        icon: Icons.accessibility_new_rounded,
                        accentColor: const Color(0xFF3B82F6),
                        onTap: isCompletedToday
                            ? null
                            : () => onLogWorkout(WorkoutCategory.backBiceps),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _WorkoutCategoryButton(
                        category: WorkoutCategory.shoulderCardio,
                        title: 'Shoulder & Cardio',
                        subtitle: isCompletedToday ? 'Completed today' : 'Delts & Conditioning',
                        icon: Icons.directions_run_rounded,
                        accentColor: const Color(0xFFEF4444),
                        onTap: isCompletedToday
                            ? null
                            : () => onLogWorkout(WorkoutCategory.shoulderCardio),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _WorkoutCategoryButton(
                        category: WorkoutCategory.legsForearms,
                        title: 'Legs & Forearms',
                        subtitle: isCompletedToday ? 'Completed today' : 'Squats & Grip',
                        icon: Icons.directions_walk_rounded,
                        accentColor: const Color(0xFF10B981),
                        onTap: isCompletedToday
                            ? null
                            : () => onLogWorkout(WorkoutCategory.legsForearms),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutCategoryButton extends StatelessWidget {
  final WorkoutCategory category;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  const _WorkoutCategoryButton({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: accentColor.withValues(alpha: 0.2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCardElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
