import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/escalation_level.dart';
import '../../services/streak_service.dart';
import 'widgets/streak_widget_preview.dart';
import 'widgets/weekly_dots_card.dart';
import 'widgets/workout_logging_panel.dart';
import 'weekly_checkin_screen.dart';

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

  void _openWeeklyCheckIn(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const WeeklyCheckInScreen(),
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
                      // 7th-Day Weekly Check-In Reminder Banner (urgent when due)
                      if (streakService.isWeeklyCheckInDue) ...[
                        _WeeklyCheckInDueBanner(
                          cycleDay: streakService.checkInCycleDay,
                          onStartCheckIn: () => _openWeeklyCheckIn(context),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Section: 2x1 Widget Live Preview Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '2x1 Home Screen Widget Preview',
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

                      const SizedBox(height: 16),

                      // Weekly Check-In Status Card (Full-Screen Flow Trigger)
                      _WeeklyCheckInStatusCard(
                        isDue: streakService.isWeeklyCheckInDue,
                        daysRemaining: streakService.daysUntilNextCheckIn,
                        latestWeight: streakService.latestCheckIn?.formattedWeight,
                        onTap: () => _openWeeklyCheckIn(context),
                      ),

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

class _WeeklyCheckInDueBanner extends StatelessWidget {
  final int cycleDay;
  final VoidCallback onStartCheckIn;

  const _WeeklyCheckInDueBanner({
    required this.cycleDay,
    required this.onStartCheckIn,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onStartCheckIn,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF9A3412), Color(0xFFFF6B00)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44FF6B00),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Day $cycleDay Weekly Check-In Due',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Tap & swipe into camera for your body photo + weight.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                color: Colors.white, size: 16),
          ],
        ),
      ),
    );
  }
}

class _WeeklyCheckInStatusCard extends StatelessWidget {
  final bool isDue;
  final int daysRemaining;
  final String? latestWeight;
  final VoidCallback onTap;

  const _WeeklyCheckInStatusCard({
    required this.isDue,
    required this.daysRemaining,
    this.latestWeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDue ? AppTheme.primaryAccent : AppTheme.borderSubtle,
            width: isDue ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppTheme.accentSubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.monitor_weight_rounded,
                color: AppTheme.primaryAccent,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weekly Physique & Weight Check-In',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isDue
                        ? 'Due now • Swipe into camera to complete'
                        : 'Next reminder in $daysRemaining day${daysRemaining == 1 ? '' : 's'}${latestWeight != null ? ' • Last: $latestWeight' : ''}',
                    style: TextStyle(
                      color: isDue ? AppTheme.primaryAccent : AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCardElevated,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isDue ? 'Check In' : 'Open',
                style: const TextStyle(
                  color: AppTheme.primaryAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
