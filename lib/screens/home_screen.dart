import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/escalation_level.dart';
import '../../services/streak_service.dart';
import 'widgets/streak_widget_preview.dart';
import 'widgets/weekly_dots_card.dart';
import 'widgets/workout_logging_panel.dart';

class HomeScreen extends StatefulWidget {
  final GlobalKey<ScaffoldState>? scaffoldKey;
  const HomeScreen({super.key, this.scaffoldKey});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _handleLogWorkout(BuildContext context, WorkoutCategory category) async {
    final streakService = context.read<StreakService>();
    await streakService.logWorkout(category: category);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E3A8A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Text('🔥', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${category.displayName} logged! Streak Safe: ${streakService.streakCount} days.',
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
  }

  void _showWorkoutModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Consumer<StreakService>(
          builder: (context, streakService, _) {
            return WorkoutLoggingPanel(
              isCompletedToday: streakService.isCompletedToday,
              onLogWorkout: (category) {
                Navigator.of(ctx).pop();
                _handleLogWorkout(context, category);
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StreakService>(
      builder: (context, streakService, child) {
        final streakCount = streakService.streakCount;
        final currentConfig = streakService.currentLevel;
        final isCompleted = streakService.isCompletedToday;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Top App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.accentSubtle,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text('🔥', style: TextStyle(fontSize: 20)),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                AppConstants.appName,
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                isCompleted
                                    ? 'Max is satisfied • Streak Active'
                                    : 'Max is monitoring your reps',
                                style: TextStyle(
                                  color: isCompleted
                                      ? const Color(0xFF10B981)
                                      : AppTheme.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (streakService.state.isTestOverride)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'TEST MODE',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Main Scrollable Content
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    children: [
                      // Section: 4x2 Widget Live Preview Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '4x2 Home Screen Widget Preview',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                          Text(
                            currentConfig.level == RageLevel.completed
                                ? 'State: Safe'
                                : 'Level ${currentConfig.levelNumber}',
                            style: TextStyle(
                              color: currentConfig.level == RageLevel.completed
                                  ? const Color(0xFF60A5FA)
                                  : AppTheme.primaryAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Live preview of the 4x2 Widget
                      StreakWidgetPreview(
                        streakCount: streakCount,
                        config: currentConfig,
                        onTap: () => _showWorkoutModal(context),
                      ),

                      const SizedBox(height: 20),

                      // Current Streak Counter Banner
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isCompleted
                                ? const Color(0x3310B981)
                                : AppTheme.borderHighlight,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: isCompleted
                                    ? const Color(0x2210B981)
                                    : AppTheme.accentSubtle,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  isCompleted ? '🛡️' : '🔥',
                                  style: const TextStyle(fontSize: 26),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '$streakCount Days',
                                        style: const TextStyle(
                                          color: AppTheme.textPrimary,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isCompleted ? 'COMPLETED' : 'INCOMPLETE',
                                        style: TextStyle(
                                          color: isCompleted
                                              ? const Color(0xFF10B981)
                                              : AppTheme.primaryAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isCompleted
                                        ? 'Streak safe until tomorrow midnight.'
                                        : 'Log today\'s workout before 11:59 PM!',
                                    style: const TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Weekly 7-day status dots
                      WeeklyDotsCard(isCompletedToday: isCompleted),

                      const SizedBox(height: 140), // space for bottom anchored panel
                    ],
                  ),
                ),

                // Bottom-anchored panel for quick workout logging
                WorkoutLoggingPanel(
                  isCompletedToday: isCompleted,
                  onLogWorkout: (category) => _handleLogWorkout(context, category),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
