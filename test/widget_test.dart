import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reprage/models/escalation_level.dart';
import 'package:reprage/models/workout_entry.dart';
import 'package:reprage/models/weekly_checkin.dart';
import 'package:reprage/core/constants/app_constants.dart';
import 'package:reprage/services/database_service.dart';
import 'package:reprage/services/streak_service.dart';
import 'package:reprage/services/weight_ocr_service.dart';
import 'package:reprage/screens/widgets/streak_widget_preview.dart';
import 'package:reprage/screens/weekly_checkin_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RepRage Escalation Engine Unit Tests', () {
    test('Completed state returns completed config regardless of time', () {
      final now = DateTime(2026, 11, 26, 21, 30); // 9:30 PM
      final config = EscalationConfig.calculate(
        isCompletedToday: true,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.completed);
      expect(config.statusText, 'Streak Safe!');
      expect(config.colorHex, '#1E3A8A');
    });

    test('Morning before start hour returns Level 1 calm waiting state', () {
      final now = DateTime(2026, 11, 26, 10, 0); // 10:00 AM
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level1);
      expect(config.statusText, 'Come back soon!');
    });

    test('Level 1 at 4:00 PM (16:00)', () {
      final now = DateTime(2026, 11, 26, 16, 15);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level1);
      expect(config.colorHex, '#1E293B');
    });

    test('Level 2 at 5:00 PM (17:00)', () {
      final now = DateTime(2026, 11, 26, 17, 30);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level2);
      expect(config.statusText, 'Still waiting...');
      expect(config.colorHex, '#1E3A3A');
    });

    test('Level 3 at 6:00 PM (18:00)', () {
      final now = DateTime(2026, 11, 26, 18, 0);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level3);
      expect(config.statusText, 'Are we going?');
      expect(config.colorHex, '#4A3B10');
    });

    test('Level 4 at 7:00 PM (19:00)', () {
      final now = DateTime(2026, 11, 26, 19, 45);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level4);
      expect(config.statusText, 'YOU PROMISED!');
      expect(config.colorHex, '#9A3412');
    });

    test('Level 5 between 8:00 PM and 11:59 PM (20:00 - 23:59)', () {
      final eightPm = DateTime(2026, 11, 26, 20, 30);
      final configEight = EscalationConfig.calculate(
        isCompletedToday: false,
        now: eightPm,
        startHour: 16,
      );
      expect(configEight.level, RageLevel.level5);
      expect(configEight.statusText, 'GO TO THE GYM NOW!');
      expect(configEight.colorHex, '#7F1D1D');

      final lateNight = DateTime(2026, 11, 26, 23, 45);
      final configLate = EscalationConfig.calculate(
        isCompletedToday: false,
        now: lateNight,
        startHour: 16,
      );
      expect(configLate.level, RageLevel.level5);
      expect(configLate.bgDrawableName, 'level_5_bg');
      expect(configLate.characterDrawableName, 'ch_level_5');
    });

    test('Levels 3-5 map cleanly to level_3_bg..level_5_bg assets', () {
      expect(EscalationConfig.level3.bgDrawableName, 'level_3_bg');
      expect(EscalationConfig.level4.bgDrawableName, 'level_4_bg');
      expect(EscalationConfig.level5.bgDrawableName, 'level_5_bg');
      expect(EscalationConfig.fromLevelNumber(5).level, RageLevel.level5);
    });
  });

  group('RepRage Workout Categories', () {
    test('Categories map to strictly four updated split display names', () {
      expect(WorkoutCategory.values.length, 4);
      expect(WorkoutCategory.chestTriceps.displayName, 'Chest & Triceps');
      expect(WorkoutCategory.backBiceps.displayName, 'Back & Biceps');
      expect(WorkoutCategory.shoulderCardio.displayName, 'Shoulder & Cardio');
      expect(WorkoutCategory.legsForearms.displayName, 'Legs & Forearms');
    });
  });

  group('2:1 Widget Preview Dynamic Streak Smoke Test', () {
    testWidgets('Renders dynamic streak count and status text cleanly for 8 days',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StreakWidgetPreview(
              streakCount: 8,
              config: EscalationConfig.level4,
            ),
          ),
        ),
      );

      expect(find.text('8'), findsOneWidget);
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('YOU PROMISED!'), findsOneWidget);
      expect(find.text('LVL 4'), findsOneWidget);

      final aspect = tester.widget<AspectRatio>(find.byType(AspectRatio));
      expect(aspect.aspectRatio, 2.0);
    });

    testWidgets('Renders dynamic streak count cleanly for 42 days safe',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StreakWidgetPreview(
              streakCount: 42,
              config: EscalationConfig.completed,
            ),
          ),
        ),
      );

      expect(find.text('42'), findsOneWidget);
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('Streak Safe!'), findsOneWidget);
      expect(find.text('SAFE'), findsOneWidget);
    });
  });

  group('Weekly Check-In Schedule & OCR Extraction Tests', () {
    test('Triggers on 7th day and continues recurring until check-in completed', () {
      // Initial cycle starting 2026-11-20 -> Day 6 (2026-11-25) not due
      expect(
        WeeklyCheckInSchedule.isDue(
          now: DateTime(2026, 11, 25, 18, 0),
          cycleStartDateStr: '2026-11-20',
          currentStreak: 6,
        ),
        isFalse,
      );

      // Day 7 (2026-11-26) -> DUE
      expect(
        WeeklyCheckInSchedule.isDue(
          now: DateTime(2026, 11, 26, 9, 0),
          cycleStartDateStr: '2026-11-20',
          currentStreak: 6,
        ),
        isTrue,
      );

      // Day 9 (overdue) -> still DUE until completed
      expect(
        WeeklyCheckInSchedule.isDue(
          now: DateTime(2026, 11, 28, 9, 0),
          cycleStartDateStr: '2026-11-20',
          currentStreak: 2,
        ),
        isTrue,
      );

      // After completion on 2026-11-26, next day (2026-11-27) is NOT due
      expect(
        WeeklyCheckInSchedule.isDue(
          now: DateTime(2026, 11, 27, 9, 0),
          lastCheckInDateStr: '2026-11-26',
          currentStreak: 8,
        ),
        isFalse,
      );

      // 7 days after completion (2026-12-03) -> DUE again
      expect(
        WeeklyCheckInSchedule.isDue(
          now: DateTime(2026, 12, 3, 9, 0),
          lastCheckInDateStr: '2026-11-26',
          currentStreak: 14,
        ),
        isTrue,
      );
    });

    test('Parses scale weight accurately from OCR text formats', () {
      final kgRes = WeightOcrService.parseWeightFromText('WEIGHT\n74.6 kg\nBMI 22.4');
      expect(kgRes.hasDetection, isTrue);
      expect(kgRes.weightValue, 74.6);
      expect(kgRes.detectedUnit, 'kg');

      final lbsRes = WeightOcrService.parseWeightFromText('165.8 lbs');
      expect(lbsRes.hasDetection, isTrue);
      expect(lbsRes.weightValue, 165.8);
      expect(lbsRes.detectedUnit, 'lbs');

      final commaRes = WeightOcrService.parseWeightFromText('68,4 kg');
      expect(commaRes.hasDetection, isTrue);
      expect(commaRes.weightValue, 68.4);
    });

    testWidgets('Full-screen WeeklyCheckInScreen renders swipe-to-camera flow',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: MaterialApp(
            home: WeeklyCheckInScreen(
              availableCamerasLoader: () async => const [],
            ),
          ),
        ),
      );

      expect(find.text('Progress Check-In Required'), findsOneWidget);
      expect(find.text('SWIPE INTO CAMERA'), findsOneWidget);

      // Swipe left on PageView into the Camera page
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('REQUIRED BODY PHOTO'), findsOneWidget);
      expect(find.text('Capture Required Body Photo'), findsOneWidget);
    });
  });

  group('DatabaseService initialization & storage test', () {
    test('DatabaseService init and storage succeeds for workouts and check-ins',
        () async {
      SharedPreferences.setMockInitialValues({});
      final dbService = DatabaseService();
      await dbService.init();

      final entry = WorkoutEntry(
        category: WorkoutCategory.chestTriceps,
        dateString: '2026-11-26',
        timestamp: DateTime(2026, 11, 26, 12, 0),
        notes: 'Test workout',
      );

      final id = await dbService.insertWorkout(entry);
      expect(id, isNonZero);

      final hasWorkout = await dbService.hasWorkoutOnDate('2026-11-26');
      expect(hasWorkout, isTrue);

      final count = await dbService.getTotalWorkoutsCount();
      expect(count, 1);

      final dates = await dbService.getCompletedDates();
      expect(dates.contains('2026-11-26'), isTrue);

      final list = await dbService.getWorkoutsForDate('2026-11-26');
      expect(list.length, 1);
      expect(list.first.category, WorkoutCategory.chestTriceps);

      final checkIn = WeeklyCheckIn(
        dateString: '2026-12-01',
        timestamp: DateTime(2026, 12, 1, 9, 0),
        weightValue: 74.5,
        weightUnit: 'kg',
        weightSource: 'photo_ocr_edited',
        bodyPhotoPath: '/tmp/body_test.jpg',
        scalePhotoPath: '/tmp/scale_test.jpg',
        streakAtCheckIn: 7,
      );

      final checkInId = await dbService.insertWeeklyCheckIn(checkIn);
      expect(checkInId, isNonZero);

      final latest = await dbService.getLatestWeeklyCheckIn();
      expect(latest, isNotNull);
      expect(latest!.weightValue, 74.5);
      expect(latest.weightSource, 'photo_ocr_edited');
      expect(latest.bodyPhotoPath, '/tmp/body_test.jpg');
    });
  });
}
