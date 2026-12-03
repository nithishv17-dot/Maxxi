import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/escalation_level.dart';
import '../../services/auth_service.dart';
import '../../services/streak_service.dart';
import 'auth/auth_widgets.dart';
import 'weekly_checkin_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  AuthService? _tryWatchAuth(BuildContext context) {
    try {
      return Provider.of<AuthService>(context);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = _tryWatchAuth(context);
    return Consumer<StreakService>(
      builder: (context, streakService, child) {
        final notificationsEnabled = streakService.hourlyNotificationsEnabled;
        final startHour = streakService.escalationStartHour;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings & Widget Tester'),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              if (authService != null && authService.isAuthenticated) ...[
                _SectionHeader(title: 'Account & MongoDB Cloud Sync'),
                Container(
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
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.accentSubtle,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              color: AppTheme.primaryAccent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  authService.currentUser?.name ?? 'Maxxi Athlete',
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  authService.currentUser?.email ?? '',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Server connection settings',
                            onPressed: () => showServerConfigDialog(context),
                            icon: const Icon(
                              Icons.cloud_outlined,
                              color: AppTheme.textMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: AppTheme.primaryAccent,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: authService.isSyncing
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.primaryAccent,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.sync_rounded,
                                      color: AppTheme.primaryAccent,
                                      size: 18,
                                    ),
                              label: Text(
                                authService.isSyncing ? 'Syncing...' : 'Sync Cloud',
                                style: const TextStyle(
                                  color: AppTheme.primaryAccent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              onPressed: authService.isSyncing
                                  ? null
                                  : () async {
                                      try {
                                        final ok = await authService.syncNow(
                                          streakService: streakService,
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                ok
                                                    ? 'Cloud state synced from MongoDB Atlas.'
                                                    : 'Unable to sync right now.',
                                              ),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(content: Text(e.toString())),
                                          );
                                        }
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF93000A),
                                foregroundColor: const Color(0xFFFFDAD6),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text(
                                'Log Out',
                                style: TextStyle(fontSize: 12),
                              ),
                              onPressed: () async {
                                await authService.logout(
                                  streakService: streakService,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Notification Settings Card
              _SectionHeader(title: 'Accountability & Nudges'),
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle, width: 1),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeTrackColor: AppTheme.primaryAccent,
                      title: const Text(
                        'Hourly Push Notifications',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: const Text(
                        'Receive escalating nudges from Maxxi between start time and midnight.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      ),
                      value: notificationsEnabled,
                      onChanged: (val) {
                        streakService.setHourlyNotificationsEnabled(val);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Escalation Start Time Card
              _SectionHeader(title: 'Escalation Engine Schedule'),
              Container(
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
                          'Start Escalating At',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.accentSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _formatHour(startHour),
                            style: const TextStyle(
                              color: AppTheme.primaryAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Between this hour and 11:59 PM, Maxxi will escalate his rage from Level 1 to Level 5 if today is incomplete.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    Slider(
                      min: 12, // 12:00 PM
                      max: 20, // 8:00 PM
                      divisions: 8,
                      value: startHour.toDouble(),
                      activeColor: AppTheme.primaryAccent,
                      inactiveColor: AppTheme.borderSubtle,
                      label: _formatHour(startHour),
                      onChanged: (val) {
                        streakService.setEscalationStartHour(val.toInt());
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Manual "Test Widget Level" Buttons
              _SectionHeader(title: 'Widget Level Tester (Debug)'),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tap any level below to instantly test and push that exact anger level to both the Home Screen preview and the Android Native 2x1 Widget.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),

                    // Test Level Buttons
                    _TestLevelButton(
                      levelNumber: 0,
                      label: 'Completed State ("Streak Safe!")',
                      colorHex: '#1E3A8A',
                      color: const Color(0xFF1E3A8A),
                      active: streakService.currentLevel.level ==
                          RageLevel.completed,
                      onTap: () => _testLevel(context, streakService, 0),
                    ),
                    const SizedBox(height: 8),
                    _TestLevelButton(
                      levelNumber: 1,
                      label: 'Level 1: 4:00 PM ("Complete streak early")',
                      colorHex: '#1E293B',
                      color: const Color(0xFF1E293B),
                      active:
                          streakService.currentLevel.level == RageLevel.level1,
                      onTap: () => _testLevel(context, streakService, 1),
                    ),
                    const SizedBox(height: 8),
                    _TestLevelButton(
                      levelNumber: 2,
                      label: 'Level 2: 5:00 PM ("Still waiting...")',
                      colorHex: '#1E3A3A',
                      color: const Color(0xFF1E3A3A),
                      active:
                          streakService.currentLevel.level == RageLevel.level2,
                      onTap: () => _testLevel(context, streakService, 2),
                    ),
                    const SizedBox(height: 8),
                    _TestLevelButton(
                      levelNumber: 3,
                      label: 'Level 3: 6:00 PM ("Are we going?")',
                      colorHex: '#4A3B10',
                      color: const Color(0xFF4A3B10),
                      active:
                          streakService.currentLevel.level == RageLevel.level3,
                      onTap: () => _testLevel(context, streakService, 3),
                    ),
                    const SizedBox(height: 8),
                    _TestLevelButton(
                      levelNumber: 4,
                      label: 'Level 4: 7:00 PM ("YOU PROMISED!")',
                      colorHex: '#9A3412',
                      color: const Color(0xFF9A3412),
                      active:
                          streakService.currentLevel.level == RageLevel.level4,
                      onTap: () => _testLevel(context, streakService, 4),
                    ),
                    const SizedBox(height: 8),
                    _TestLevelButton(
                      levelNumber: 5,
                      label: 'Level 5: 8:00 PM - 11:59 PM ("GO TO THE GYM NOW!")',
                      colorHex: '#7F1D1D',
                      color: const Color(0xFF7F1D1D),
                      gradientEndColor: const Color(0xFFEA580C),
                      active:
                          streakService.currentLevel.level == RageLevel.level5,
                      onTap: () => _testLevel(context, streakService, 5),
                    ),

                    const SizedBox(height: 16),

                    if (streakService.state.isTestOverride)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                                color: AppTheme.primaryAccent, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.restore_rounded,
                              color: AppTheme.primaryAccent),
                          label: const Text(
                            'Exit Test Mode & Restore Real-Time',
                            style: TextStyle(
                              color: AppTheme.primaryAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () {
                            streakService.resetTestOverride();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Restored real-time escalation status.'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Weekly Check-In Reminder Tester
              _SectionHeader(title: '7th-Day Check-In Flow'),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      streakService.isWeeklyCheckInDue
                          ? 'Weekly Check-In is currently DUE (Day ${streakService.checkInCycleDay}). Reminders recur until completed.'
                          : 'Next check-in reminder in ${streakService.daysUntilNextCheckIn} day(s).',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppTheme.primaryAccent),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.notifications_active_rounded,
                                color: AppTheme.primaryAccent, size: 18),
                            label: const Text(
                              'Simulate Day 7',
                              style: TextStyle(
                                color: AppTheme.primaryAccent,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            onPressed: () {
                              streakService.simulateWeeklyCheckInDue();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Simulated 7th-day reminder! Check Home Screen or notification.'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.camera_alt_rounded, size: 18),
                            label: const Text(
                              'Open Check-In',
                              style: TextStyle(fontSize: 12),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  fullscreenDialog: true,
                                  builder: (_) => const WeeklyCheckInScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // About Section
              _SectionHeader(title: 'App & Mascot Info'),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle, width: 1),
                ),
                child: Column(
                  children: [
                    _InfoRow(label: 'Application', value: AppConstants.appName),
                    const Divider(color: AppTheme.borderSubtle, height: 20),
                    _InfoRow(label: 'Accountability Mascot', value: AppConstants.mascotName),
                    const Divider(color: AppTheme.borderSubtle, height: 20),
                    _InfoRow(label: 'Home Widget', value: '2x1 Grid (Native XML)'),
                    const Divider(color: AppTheme.borderSubtle, height: 20),
                    _InfoRow(
                      label: 'Storage Mode',
                      value: 'MongoDB Atlas Cloud + Local Cache',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  void _testLevel(
      BuildContext context, StreakService service, int levelNumber) {
    service.testWidgetLevel(levelNumber);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.surfaceCardElevated,
        content: Text(
          'Pushed Level $levelNumber to Home Screen & Native Widget!',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatHour(int hour) {
    if (hour == 12) return '12:00 PM';
    if (hour > 12) return '${hour - 12}:00 PM';
    return '$hour:00 AM';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _TestLevelButton extends StatelessWidget {
  final int levelNumber;
  final String label;
  final String colorHex;
  final Color color;
  final Color? gradientEndColor;
  final bool active;
  final VoidCallback onTap;

  const _TestLevelButton({
    required this.levelNumber,
    required this.label,
    required this.colorHex,
    required this.color,
    this.gradientEndColor,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: gradientEndColor == null ? color : null,
          gradient: gradientEndColor != null
              ? LinearGradient(
                  colors: [color, gradientEndColor!],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? Colors.white : Colors.transparent,
            width: active ? 2 : 0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (active)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'ACTIVE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
