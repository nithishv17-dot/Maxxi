import 'package:flutter/material.dart';

enum RageLevel {
  completed,
  level1,
  level2,
  level3,
  level4,
  level5,
  level6,
}

class EscalationConfig {
  final RageLevel level;
  final int levelNumber; // 0 for completed, 1..6
  final String statusText;
  final String subText;
  final Color backgroundColor;
  final Color? gradientEndColor;
  final String assetName; // e.g. 'max_level_1.png'
  final String drawableName; // e.g. 'max_level_1'
  final String colorHex;
  final String? gradientHex;

  const EscalationConfig({
    required this.level,
    required this.levelNumber,
    required this.statusText,
    required this.subText,
    required this.backgroundColor,
    this.gradientEndColor,
    required this.assetName,
    required this.drawableName,
    required this.colorHex,
    this.gradientHex,
  });

  String get assetPath => 'assets/mascot/$assetName';

  static const EscalationConfig completed = EscalationConfig(
    level: RageLevel.completed,
    levelNumber: 0,
    statusText: 'Streak Safe!',
    subText: 'Great work today. Max is proud!',
    backgroundColor: Color(0xFF1E3A8A), // Calm Blue
    assetName: 'max_completed.png',
    drawableName: 'max_completed',
    colorHex: '#1E3A8A',
  );

  static const EscalationConfig level1 = EscalationConfig(
    level: RageLevel.level1,
    levelNumber: 1,
    statusText: 'Come back soon!',
    subText: 'Max is waiting patiently for your session.',
    backgroundColor: Color(0xFF1E293B), // Dark Slate Blue
    assetName: 'max_level_1.png',
    drawableName: 'max_level_1',
    colorHex: '#1E293B',
  );

  static const EscalationConfig level2 = EscalationConfig(
    level: RageLevel.level2,
    levelNumber: 2,
    statusText: 'Still waiting...',
    subText: 'Max glanced at the clock. Time to get ready.',
    backgroundColor: Color(0xFF1E3A3A), // Muted Teal
    assetName: 'max_level_2.png',
    drawableName: 'max_level_2',
    colorHex: '#1E3A3A',
  );

  static const EscalationConfig level3 = EscalationConfig(
    level: RageLevel.level3,
    levelNumber: 3,
    statusText: 'Are we going?',
    subText: 'Max grabbed the dumbbells. Let\'s move!',
    backgroundColor: Color(0xFF4A3B10), // Dark Amber/Gold
    assetName: 'max_level_3.png',
    drawableName: 'max_level_3',
    colorHex: '#4A3B10',
  );

  static const EscalationConfig level4 = EscalationConfig(
    level: RageLevel.level4,
    levelNumber: 4,
    statusText: 'YOU PROMISED!',
    subText: 'Max is grinding his teeth. Put the shoes on!',
    backgroundColor: Color(0xFF9A3412), // Burnt Orange
    assetName: 'max_level_4.png',
    drawableName: 'max_level_4',
    colorHex: '#9A3412',
  );

  static const EscalationConfig level5 = EscalationConfig(
    level: RageLevel.level5,
    levelNumber: 5,
    statusText: 'GO TO THE GYM NOW!',
    subText: 'Steam rising! Your streak is in critical danger!',
    backgroundColor: Color(0xFF7F1D1D), // Deep Crimson
    assetName: 'max_level_5.png',
    drawableName: 'max_level_5',
    colorHex: '#7F1D1D',
  );

  static const EscalationConfig level6 = EscalationConfig(
    level: RageLevel.level6,
    levelNumber: 6,
    statusText: 'STREAK IS ON FIRE!',
    subText: 'FINAL WARNING! Midnight streak wipeout imminent!',
    backgroundColor: Color(0xFF1C0A00), // Dark Fire Base
    gradientEndColor: Color(0xFFEA580C), // Fire Gradient
    assetName: 'max_level_6.png',
    drawableName: 'max_level_6',
    colorHex: '#1C0A00',
    gradientHex: '#EA580C',
  );

  static EscalationConfig fromLevelNumber(int num) {
    switch (num) {
      case 0:
        return completed;
      case 1:
        return level1;
      case 2:
        return level2;
      case 3:
        return level3;
      case 4:
        return level4;
      case 5:
        return level5;
      case 6:
        return level6;
      default:
        return level1;
    }
  }

  /// Calculates the active level given the current time, completed state, and start hour
  static EscalationConfig calculate({
    required bool isCompletedToday,
    required DateTime now,
    int startHour = 16, // Default 4:00 PM
  }) {
    if (isCompletedToday) {
      return completed;
    }

    final currentHour = now.hour;

    // Before escalation start time, keep Level 1 calm waiting state
    if (currentHour < startHour) {
      return level1;
    }

    // Between startHour and midnight, escalate through levels 1 to 6
    // Default:
    // startHour = 16 (4 PM) -> Level 1
    // startHour + 1 = 17 (5 PM) -> Level 2
    // startHour + 2 = 18 (6 PM) -> Level 3
    // startHour + 3 = 19 (7 PM) -> Level 4
    // startHour + 4 = 20..21 (8 PM - 9:59 PM) -> Level 5
    // startHour + 6 = 22..23 (10 PM - 11:59 PM) -> Level 6
    final diff = currentHour - startHour;
    if (diff == 0) {
      return level1;
    } else if (diff == 1) {
      return level2;
    } else if (diff == 2) {
      return level3;
    } else if (diff == 3) {
      return level4;
    } else if (diff >= 4 && currentHour < 22) {
      return level5;
    } else {
      return level6;
    }
  }
}
