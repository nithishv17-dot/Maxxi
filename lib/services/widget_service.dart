import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../core/constants/app_constants.dart';
import '../models/escalation_level.dart';

class WidgetService {
  static Future<void> updateNativeWidget({
    required int streakCount,
    required EscalationConfig config,
    required bool isCompletedToday,
    bool isWeeklyCheckInDue = false,
  }) async {
    if (kIsWeb) return; // Native home widgets are Android/mobile-only
    try {
      await HomeWidget.saveWidgetData<int>(
        'streak_count',
        streakCount,
      );
      await HomeWidget.saveWidgetData<int>(
        AppConstants.keyStreakCount,
        streakCount,
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetStatusText,
        config.statusText,
      );
      await HomeWidget.saveWidgetData<int>(
        'level',
        config.levelNumber,
      );
      await HomeWidget.saveWidgetData<int>(
        AppConstants.keyWidgetLevel,
        config.levelNumber,
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetColorHex,
        config.colorHex,
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetGradientHex,
        config.gradientHex ?? '',
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetAsset,
        config.drawableName,
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetBgAsset,
        config.bgDrawableName,
      );
      await HomeWidget.saveWidgetData<String>(
        AppConstants.keyWidgetCharacterAsset,
        config.characterDrawableName,
      );
      await HomeWidget.saveWidgetData<bool>(
        'is_completed_today',
        isCompletedToday,
      );
      await HomeWidget.saveWidgetData<bool>(
        AppConstants.keyIsCompletedToday,
        isCompletedToday,
      );
      await HomeWidget.saveWidgetData<bool>(
        AppConstants.keyWidgetCheckInDue,
        isWeeklyCheckInDue,
      );

      // Trigger native widget refresh
      await HomeWidget.updateWidget(
        androidName: AppConstants.androidWidgetProvider,
      );
    } catch (e) {
      // In case native widget is not attached or platform channel error
      // log without crashing offline-first experience
    }
  }
}
