import 'package:flutter/material.dart';

enum RageLevel {
  completed,
  level1,
  level2,
  level3,
  level4,
  level5,
}

class EscalationConfig {
  final RageLevel level;
  final int levelNumber; // 0 for completed/safe, 1..5 for escalation levels
  final String statusText;
  final String subText;
  final Color backgroundColor;
  final Color? gradientEndColor;
  final String assetName; // e.g. 'max_level_1.png'
  final String drawableName; // e.g. 'max_level_1'
  final String bgAssetName; // e.g. 'bg_level_1.png' or 'level_3_bg.png'
  final String bgDrawableName; // e.g. 'bg_level_1' or 'level_3_bg'
  final String characterAssetName; // e.g. 'ch_level_1.png'
  final String characterDrawableName; // e.g. 'ch_level_1'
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
    required this.bgAssetName,
    required this.bgDrawableName,
    required this.characterAssetName,
    required this.characterDrawableName,
    required this.colorHex,
    this.gradientHex,
  });

  String get assetPath => 'assets/mascot/$assetName';
  String get bgAssetPath => 'assets/mascot/$bgAssetName';
  String get characterAssetPath => 'assets/mascot/$characterAssetName';

  static const EscalationConfig completed = EscalationConfig(
    level: RageLevel.completed,
    levelNumber: 0,
    statusText: 'Streak Safe!',
    subText: 'Great work today. Max is proud!',
    backgroundColor: Color(0xFF1E3A8A), // Calm Blue
    assetName: 'max_completed.png',
    drawableName: 'max_completed',
    bgAssetName: 'bg_level_0.png',
    bgDrawableName: 'bg_level_0',
    characterAssetName: 'ch_level_0.png',
    characterDrawableName: 'ch_level_0',
    colorHex: '#1E3A8A',
  );

  static const EscalationConfig level1 = EscalationConfig(
    level: RageLevel.level1,
    levelNumber: 1,
    statusText: 'Complete streak early',
    subText: 'Complete today\'s workout early to keep Maxxi calm.',
    backgroundColor: Color(0xFF1E293B), // Dark Slate Blue
    assetName: 'max_level_1.png',
    drawableName: 'max_level_1',
    bgAssetName: 'bg_level_1.png',
    bgDrawableName: 'bg_level_1',
    characterAssetName: 'ch_level_1.png',
    characterDrawableName: 'ch_level_1',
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
    bgAssetName: 'bg_level_2.png',
    bgDrawableName: 'bg_level_2',
    characterAssetName: 'ch_level_2.png',
    characterDrawableName: 'ch_level_2',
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
    bgAssetName: 'level_3_bg.png',
    bgDrawableName: 'level_3_bg',
    characterAssetName: 'ch_level_3.png',
    characterDrawableName: 'ch_level_3',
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
    bgAssetName: 'level_4_bg.png',
    bgDrawableName: 'level_4_bg',
    characterAssetName: 'ch_level_4.png',
    characterDrawableName: 'ch_level_4',
    colorHex: '#9A3412',
  );

  static const EscalationConfig level5 = EscalationConfig(
    level: RageLevel.level5,
    levelNumber: 5,
    statusText: 'GO TO THE GYM NOW!',
    subText: 'Steam rising! Midnight streak wipeout imminent!',
    backgroundColor: Color(0xFF7F1D1D), // Deep Crimson
    gradientEndColor: Color(0xFFEA580C), // Fire Accent
    assetName: 'max_level_5.png',
    drawableName: 'max_level_5',
    bgAssetName: 'level_5_bg.png',
    bgDrawableName: 'level_5_bg',
    characterAssetName: 'ch_level_5.png',
    characterDrawableName: 'ch_level_5',
    colorHex: '#7F1D1D',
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
      case 6:
        return level5;
      default:
        return level1;
    }
  }

  /// Calculates the active level (Safe State + Levels 1..5) given the current time,
  /// completed state, and escalation start hour up to 11:59 PM.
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

    // Between startHour and 11:59 PM, escalate through Levels 1 to 5:
    // Default (startHour = 16 / 4 PM):
    // 4:00 PM -> Level 1
    // 5:00 PM -> Level 2
    // 6:00 PM -> Level 3
    // 7:00 PM -> Level 4
    // 8:00 PM - 11:59 PM -> Level 5
    final diff = currentHour - startHour;
    if (diff == 0) {
      return level1;
    } else if (diff == 1) {
      return level2;
    } else if (diff == 2) {
      return level3;
    } else if (diff == 3) {
      return level4;
    } else {
      return level5;
    }
  }
}
