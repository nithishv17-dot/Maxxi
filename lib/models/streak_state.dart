import 'escalation_level.dart';

class StreakState {
  final int streakCount;
  final bool isCompletedToday;
  final String? lastCompletedDate;
  final EscalationConfig escalationConfig;
  final bool isTestOverride;

  const StreakState({
    required this.streakCount,
    required this.isCompletedToday,
    this.lastCompletedDate,
    required this.escalationConfig,
    this.isTestOverride = false,
  });

  StreakState copyWith({
    int? streakCount,
    bool? isCompletedToday,
    String? lastCompletedDate,
    EscalationConfig? escalationConfig,
    bool? isTestOverride,
  }) {
    return StreakState(
      streakCount: streakCount ?? this.streakCount,
      isCompletedToday: isCompletedToday ?? this.isCompletedToday,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
      escalationConfig: escalationConfig ?? this.escalationConfig,
      isTestOverride: isTestOverride ?? this.isTestOverride,
    );
  }
}
