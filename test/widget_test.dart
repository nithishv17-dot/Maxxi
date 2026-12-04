import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maxxi/models/escalation_level.dart';
import 'package:maxxi/models/exercise_log.dart';
import 'package:maxxi/models/workout_entry.dart';
import 'package:maxxi/models/weekly_checkin.dart';
import 'package:maxxi/core/constants/app_constants.dart';
import 'package:maxxi/services/api_client.dart';
import 'package:maxxi/services/auth_service.dart';
import 'package:maxxi/services/database_service.dart';
import 'package:maxxi/services/streak_service.dart';
import 'package:maxxi/services/weight_ocr_service.dart';
import 'package:maxxi/screens/auth/auth_gate.dart';
import 'package:maxxi/screens/auth/login_screen.dart';
import 'package:maxxi/screens/auth/signup_screen.dart';
import 'package:maxxi/screens/widgets/streak_flame_icon.dart';
import 'package:maxxi/screens/widgets/streak_widget_preview.dart';
import 'package:maxxi/screens/weekly_checkin_screen.dart';
import 'package:maxxi/screens/home_screen.dart';
import 'package:maxxi/screens/history_screen.dart';
import 'package:maxxi/screens/muscle_exercises_screen.dart';
import 'package:maxxi/screens/strength_graphs_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Maxxi Escalation Engine Unit Tests', () {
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

    test('Morning before start hour returns Level 1 early prompt state', () {
      final now = DateTime(2026, 11, 26, 10, 0); // 10:00 AM
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level1);
      expect(config.statusText, 'Complete streak early');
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

  group('Maxxi Workout Categories', () {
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
      final incompleteFlame = tester.widget<StreakFlameIcon>(
        find.byType(StreakFlameIcon),
      );
      expect(incompleteFlame.isCompleted, isFalse);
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
      final completedFlame = tester.widget<StreakFlameIcon>(
        find.byType(StreakFlameIcon),
      );
      expect(completedFlame.isCompleted, isTrue);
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

      // Verify single daily completion enforcement on same date
      await dbService.insertWorkout(
        WorkoutEntry(
          category: WorkoutCategory.backBiceps,
          dateString: '2026-11-26',
          timestamp: DateTime(2026, 11, 26, 18, 0),
        ),
      );
      expect(await dbService.getTotalWorkoutsCount(), 1);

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

  group('Muscle Exercises & Set Logger Navigation & Flow Tests', () {
    testWidgets(
        'Tapping Chest & Triceps redirects to MuscleExercisesScreen and logs sets',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );

      // Tap Chest & Triceps on HomeScreen
      await tester.tap(find.text('Chest & Triceps'));
      await tester.pumpAndSettle();

      // Verify redirect to MuscleExercisesScreen with aligned Chest & Triceps variants
      expect(find.byType(MuscleExercisesScreen), findsOneWidget);
      expect(find.text('Select a muscle to log sets'), findsOneWidget);
      expect(find.text('Flat press'), findsOneWidget);
      expect(find.text('Incline press'), findsOneWidget);
      expect(find.text('Lower chest'), findsOneWidget);
      expect(find.text('Chest flys'), findsOneWidget);
      expect(find.text('0 Logged'), findsOneWidget);

      // Tap an exercise to open the Set Logger modal (single-box 12 rps ON by default)
      await tester.tap(find.text('Flat press'));
      await tester.pumpAndSettle();
      expect(find.text('Enter weight (kg) per set (12 reps)'), findsOneWidget);
      expect(find.text('Set 1'), findsOneWidget);
      expect(find.text('Set 3'), findsOneWidget);
      expect(find.text('Session Vol: 0 kg'), findsOneWidget);
      expect(find.byKey(const Key('rps_12_toggle')), findsOneWidget);
      expect(find.byKey(const Key('weight_field_0')), findsOneWidget);
      expect(find.byKey(const Key('reps_field_0')), findsNothing);

      // Enter single-dumbbell weight and toggle 2x in single-box mode (uses 12 reps)
      await tester.enterText(find.byKey(const Key('weight_field_0')), '10');
      await tester.pumpAndSettle();
      expect(find.text('Session Vol: 120 kg'), findsOneWidget);

      await tester.tap(find.byKey(const Key('double_weight_btn_0')));
      await tester.pumpAndSettle();
      expect(find.text('2×'), findsOneWidget);
      expect(find.text('Session Vol: 240 kg'), findsOneWidget);

      // Switch Prefer 12 rps OFF to enter double-box mode with custom reps & 2x active
      await tester.tap(find.byKey(const Key('rps_12_toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Enter weight (kg) & reps per set'), findsOneWidget);
      expect(find.byKey(const Key('reps_field_0')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('reps_field_0')))
            .controller!
            .text,
        '12',
      );
      expect(find.text('Session Vol: 240 kg'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('reps_field_0')), '8');
      await tester.pumpAndSettle();
      expect(find.text('Session Vol: 160 kg'), findsOneWidget);

      // Toggle Double weight off before saving custom weights x reps
      await tester.tap(find.byKey(const Key('double_weight_btn_0')));
      await tester.pumpAndSettle();

      // Add Set 4 and verify delete icon appears, then remove it
      await tester.tap(find.text('Add Set'));
      await tester.pumpAndSettle();
      expect(find.text('Set 4'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      expect(find.text('Set 4'), findsNothing);

      // Enter weights x reps into Set 1 and Set 2 and verify live volume
      await tester.enterText(find.byKey(const Key('weight_field_0')), '20');
      await tester.enterText(find.byKey(const Key('reps_field_0')), '10');
      await tester.enterText(find.byKey(const Key('weight_field_1')), '22.5');
      await tester.enterText(find.byKey(const Key('reps_field_1')), '8');
      await tester.pumpAndSettle();
      expect(find.text('Session Vol: 380 kg'), findsOneWidget);

      await tester.tap(find.text('Save Sets'));
      await tester.pumpAndSettle();

      expect(
        find.text('20kg × 10 • 22.5kg × 8 • Vol 380 kg'),
        findsOneWidget,
      );
      expect(find.text('PR 22.5 kg'), findsOneWidget);
      expect(find.text('1 Logged'), findsOneWidget);

      // Finish & Save Workout returns to HomeScreen and updates streak
      await tester.tap(find.text('Finish & Save Workout'));
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(streakService.isCompletedToday, isTrue);
      expect(streakService.streakCount, 1);
      expect(find.text('Done (1/1)'), findsOneWidget);
    });
  });

  group('Strength Graphs Screen Tests', () {
    testWidgets('Renders clean empty state for fresh account with no logged data',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await DatabaseService().setActiveUserId('fresh_empty_user');
      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: const MaterialApp(
            home: StrengthGraphsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Strength Graphs'), findsOneWidget);
      expect(find.text('0 Logged'), findsOneWidget);
      expect(find.text('Self Weight'), findsAtLeastNWidgets(1));
      expect(find.text('Chest'), findsOneWidget);
      expect(find.text('Flat press'), findsOneWidget);
      expect(find.text('Incline press'), findsOneWidget);
      expect(find.text('Lower chest'), findsOneWidget);
      expect(find.text('Chest flys'), findsOneWidget);
      expect(find.text('0 kg'), findsAtLeastNWidgets(2));
      expect(find.textContaining('No bodyweight check-ins recorded yet.'),
          findsOneWidget);
      expect(
          find.textContaining('No chest sets logged yet.'), findsOneWidget);
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Isolate line'), findsOneWidget);

      // Scroll to and tap Isolate line toggle
      await tester.ensureVisible(find.text('Isolate line'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Isolate line'));
      await tester.pumpAndSettle();
      expect(find.text('Reset to all'), findsOneWidget);
    });

    test('Same-day sets aggregate into one calendar week point without fake multi-week progression', () {
      final session = ExerciseSessionRecord(
        exerciseId: 'lateral-raises',
        categoryId: 'shoulder_cardio',
        dateString: '2026-12-04',
        timestamp: DateTime(2026, 12, 4, 15, 30),
        sets: ExerciseSetEntry.parseList(['5x12', '7.5x10', '10x8']),
      );

      expect(session.topWeight, 10.0);
      expect(session.totalVolume, 215.0);

      // Single day with 3 sets produces 1 point at W1 (never W1, W2, W3)
      final singleDayWeightPts = WorkoutAnalyticsHelper.bucketSessionsByWeek(
        sessions: [session],
        useVolume: false,
      );
      expect(singleDayWeightPts.length, 1);
      expect(singleDayWeightPts.first.weekLabel, 'W1');
      expect(singleDayWeightPts.first.value, 10.0);
      expect(singleDayWeightPts.first.date, DateTime(2026, 12, 4, 15, 30));

      // Multi-week sessions map to true calendar weeks with distinct real dates
      final earlierSession = ExerciseSessionRecord(
        exerciseId: 'lateral-raises',
        categoryId: 'shoulder_cardio',
        dateString: '2026-11-20',
        timestamp: DateTime(2026, 11, 20, 18, 0),
        sets: ExerciseSetEntry.parseList(['7.5x10', '7.5x10']),
      );
      final multiWeekPts = WorkoutAnalyticsHelper.bucketSessionsByWeek(
        sessions: [earlierSession, session],
        useVolume: false,
      );
      expect(multiWeekPts.length, 2);
      expect(multiWeekPts[0].weekLabel, 'W1');
      expect(multiWeekPts[0].value, 7.5);
      expect(multiWeekPts[0].date, DateTime(2026, 11, 20, 18, 0));
      expect(multiWeekPts[1].weekLabel, 'W3');
      expect(multiWeekPts[1].value, 10.0);
      expect(multiWeekPts[1].date, DateTime(2026, 12, 4, 15, 30));

      final records = WorkoutAnalyticsHelper.summarizeExerciseRecords(
        [earlierSession, session],
        currentDateString: '2026-12-04',
      );
      expect(records.prWeight, 10.0);
      expect(records.prVolume, 215.0);
      expect(records.previousSession?.dateString, '2026-11-20');
    });

    testWidgets(
        'Tapping plotted points displays distinct real dates, PR, Prev, and Volume toggle',
        (WidgetTester tester) async {
      const uid = 'user_with_date_points';
      final now = DateTime.now();
      final week3Date = DateTime(now.year, now.month, now.day, 15, 0);
      final week1Date = week3Date.subtract(const Duration(days: 14));
      final week1Str = StreakService.formatDate(week1Date);
      final week3Str = StreakService.formatDate(week3Date);
      final fmt = DateFormat('dd MMM yyyy');
      final w1Label = fmt.format(week1Date);
      final w3Label = fmt.format(week3Date);

      SharedPreferences.setMockInitialValues({
        AppConstants.keyActiveUserId: uid,
        AppConstants.scopedUserKey('maxxi_exercise_history', uid): jsonEncode({
          'flat-press': [
            {
              'exerciseId': 'flat-press',
              'categoryId': 'chest_triceps',
              'dateString': week1Str,
              'timestamp': week1Date.toIso8601String(),
              'sets': ['50x10', '50x10'],
            },
            {
              'exerciseId': 'flat-press',
              'categoryId': 'chest_triceps',
              'dateString': week3Str,
              'timestamp': week3Date.toIso8601String(),
              'sets': ['57.5x8'],
            },
          ],
        }),
      });

      await DatabaseService().setActiveUserId(uid);
      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: const MaterialApp(
            home: StrengthGraphsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      expect(find.text('57.5 kg'), findsOneWidget);
      expect(find.text('PR: 57.5 kg ($w3Label)'), findsOneWidget);
      expect(find.text('Prev: 50kg × 10 ($w1Label)'), findsOneWidget);

      // Tap W3 point on the Chest chart container (first active chart since Self Weight is empty)
      final chestChart = find.descendant(
        of: find.byType(GestureDetector),
        matching: find.byType(CustomPaint),
      ).last;
      await tester.ensureVisible(chestChart);
      await tester.pumpAndSettle();

      final box = tester.getRect(chestChart);
      final plotW = box.width - 32.0 - 12.0;
      final plotH = box.height - 16.0 - 24.0;
      final tapW3X = box.left + 32.0 + (2 / 7) * plotW;
      final tapW3Y = box.top + 16.0 + plotH - (57.5 / 100.0) * plotH;

      await tester.tapAt(Offset(tapW3X, tapW3Y));
      await tester.pumpAndSettle();

      expect(find.text('Point value'), findsOneWidget);
      expect(find.text('W3 ($w3Label) • 57.5 kg'), findsOneWidget);

      // Switch to Volume mode and verify session volume metric
      await tester.ensureVisible(find.text('Volume'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volume'));
      await tester.pumpAndSettle();

      expect(find.text('Peak volume'), findsOneWidget);
      expect(find.text('1000 kg vol'), findsOneWidget);
    });
  });

  group('Maxxi Authentication & Cloud Sync Tests', () {
    tearDown(() {
      ApiClient().resetHttpClient();
    });

    test('Configured GOOGLE_CLIENT_ID matches Web OAuth Client ID', () {
      expect(
        AppConstants.googleServerClientId,
        '57219954065-ntq2tpaj57jgqcqivedd09cjfaqnl6e1.apps.googleusercontent.com',
      );
    });

    testWidgets('LoginScreen & SignUpScreen render Maxxi copy, validation, and password toggle',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());
      final authService = AuthService();
      await tester.runAsync(() => authService.init(streakService: streakService));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: streakService),
            ChangeNotifierProvider.value(value: authService),
          ],
          child: const MaterialApp(home: AuthGate()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Login screen Maxxi branding & fixed HTTPS Vercel endpoint
      expect(ApiClient().defaultBaseUrl, 'https://maxxi-rho.vercel.app');
      expect(Uri.parse(ApiClient().defaultBaseUrl).scheme, 'https');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsNothing);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        find.text('Sign in to keep your Maxxi streak alive.'),
        findsOneWidget,
      );
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Create an account'), findsOneWidget);

      // Toggle password visibility
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      // Switch to Sign Up screen
      await tester.ensureVisible(find.text('Create an account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsNothing);
      expect(find.text('Start your streak'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);

      // Validate minimum 8-char password
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Alex Rivera');
      await tester.enterText(fields.at(1), 'alex@maxxi.fit');
      await tester.enterText(fields.at(2), '12345');
      await tester.ensureVisible(find.text('Create Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
    });

    test('AuthService login hydrates cloud state and logout isolates user cache',
        () async {
      SharedPreferences.setMockInitialValues({});
      final today = StreakService.formatDate(DateTime.now());

      ApiClient().setHttpClientForTests(MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['password'] == 'WrongPass1') {
            return http.Response(
              jsonEncode({'error': 'Invalid email or password.'}),
              401,
            );
          }
          return http.Response(
            jsonEncode({
              'token': 'jwt_test_token_123',
              'user': {
                'id': 'user_abc',
                'name': 'Alex Rivera',
                'email': 'alex@maxxi.fit',
                'authProvider': 'local',
                'escalationStartHour': 17,
                'hourlyNotificationsEnabled': true,
              },
              'state': {
                'user': {
                  'id': 'user_abc',
                  'name': 'Alex Rivera',
                  'email': 'alex@maxxi.fit',
                },
                'streak': {
                  'streakCount': 5,
                  'lastCompletedDate': today,
                  'checkInCycleStartDate': today,
                  'escalationStartHour': 17,
                  'hourlyNotificationsEnabled': true,
                },
                'workouts': [
                  {
                    'category': 'chest_triceps',
                    'date_string': today,
                    'timestamp': DateTime.now().toIso8601String(),
                    'notes': 'Flat press: 60/65/70 kg',
                  },
                ],
                'weeklyCheckIns': [
                  {
                    'date_string': today,
                    'timestamp': DateTime.now().toIso8601String(),
                    'weight_value': 73.2,
                    'weight_unit': 'kg',
                    'weight_source': 'manual',
                    'body_photo_path': 'cloud_photo.jpg',
                    'streak_at_checkin': 5,
                  },
                ],
                'exerciseSetsByCategory': {
                  'chest_triceps': {
                    'flat-press': ['60', '65', '70'],
                  },
                },
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }));

      final streakService = StreakService();
      await streakService.init();
      final authService = AuthService();
      await authService.init(streakService: streakService);

      // Wrong password throws clear ApiException
      await expectLater(
        () => authService.login(
          email: 'alex@maxxi.fit',
          password: 'WrongPass1',
          streakService: streakService,
        ),
        throwsA(isA<ApiException>()),
      );
      expect(authService.isAuthenticated, isFalse);

      // Valid login hydrates StreakService & local DB
      await authService.login(
        email: 'alex@maxxi.fit',
        password: 'CorrectPass1',
        streakService: streakService,
      );
      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser?.name, 'Alex Rivera');
      expect(streakService.streakCount, 5);
      expect(streakService.isCompletedToday, isTrue);
      expect(streakService.escalationStartHour, 17);
      expect(streakService.checkIns.length, 1);

      // Logout clears user session & scoped local cache
      await authService.logout(streakService: streakService);
      expect(authService.isAuthenticated, isFalse);
      expect(streakService.streakCount, 0);
      expect(streakService.isCompletedToday, isFalse);
      expect(streakService.checkIns, isEmpty);
    });

    testWidgets(
        'Continue with Google triggers native picker flow without manual token dialog and surfaces cancellations',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      ApiClient().setHttpClientForTests(MockClient((request) async {
        if (request.url.path == '/api/auth/google') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['idToken'], 'native-google-id-token');
          return http.Response(
            jsonEncode({
              'token': 'maxxi_jwt_google',
              'user': {
                'id': 'google_user_1',
                'name': 'Jordan Maxxi',
                'email': 'jordan@maxxi.fit',
                'authProvider': 'google',
              },
              'state': {
                'user': {
                  'id': 'google_user_1',
                  'name': 'Jordan Maxxi',
                  'email': 'jordan@maxxi.fit',
                },
                'streak': {'streakCount': 3},
                'workouts': [],
                'weeklyCheckIns': [],
                'exerciseSetsByCategory': {},
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }));

      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());
      final authService = AuthService();
      await tester.runAsync(() => authService.init(streakService: streakService));

      // 1. Cancellation surfaces readable error banner without manual token prompt
      authService.setGoogleTokenFetcherForTests(() async => null);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: streakService),
            ChangeNotifierProvider.value(value: authService),
          ],
          child: const MaterialApp(home: AuthGate()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('Google Sign-In (Dev Fallback)'), findsNothing);
      expect(find.text('Google sign-in was cancelled.'), findsOneWidget);
      expect(authService.isAuthenticated, isFalse);

      // 2. Native picker returning an idToken authenticates against /api/auth/google
      authService.setGoogleTokenFetcherForTests(
        () async => 'native-google-id-token',
      );
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();

      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser?.email, 'jordan@maxxi.fit');
      expect(streakService.streakCount, 3);
    });

    testWidgets(
        'Switching accounts isolates local data and new user starts with empty History & Graphs',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final today = StreakService.formatDate(DateTime.now());

      ApiClient().setHttpClientForTests(MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({
              'token': 'jwt_user_a',
              'user': {
                'id': 'user_a_id',
                'name': 'User A',
                'email': 'a@maxxi.fit',
              },
              'state': {
                'user': {'id': 'user_a_id', 'name': 'User A', 'email': 'a@maxxi.fit'},
                'streak': {'streakCount': 4, 'lastCompletedDate': today},
                'workouts': [
                  {
                    'category': 'chest_triceps',
                    'date_string': today,
                    'timestamp': DateTime.now().toIso8601String(),
                  }
                ],
                'weeklyCheckIns': [
                  {
                    'date_string': today,
                    'timestamp': DateTime.now().toIso8601String(),
                    'weight_value': 78.0,
                    'weight_unit': 'kg',
                    'weight_source': 'manual',
                    'body_photo_path': 'a_body.jpg',
                    'streak_at_checkin': 4,
                  }
                ],
                'exerciseSetsByCategory': {
                  'chest_triceps': {
                    'flat-press': ['80', '85']
                  }
                },
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/auth/signup') {
          return http.Response(
            jsonEncode({
              'token': 'jwt_user_b',
              'user': {
                'id': 'user_b_id',
                'name': 'User B',
                'email': 'b@maxxi.fit',
              },
              'state': {
                'user': {'id': 'user_b_id', 'name': 'User B', 'email': 'b@maxxi.fit'},
                'streak': {'streakCount': 0, 'lastCompletedDate': null},
                'workouts': [],
                'weeklyCheckIns': [],
                'exerciseSetsByCategory': {},
              },
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      }));

      final streakService = StreakService();
      await tester.runAsync(() => streakService.init());
      final authService = AuthService();
      await tester.runAsync(() => authService.init(streakService: streakService));

      // Login as User A with populated workouts, check-ins, and sets
      await tester.runAsync(() => authService.login(
            email: 'a@maxxi.fit',
            password: 'Password123!',
            streakService: streakService,
          ));
      expect(streakService.streakCount, 4);
      expect(streakService.checkIns.length, 1);

      // Logout and sign up as brand new User B
      await tester.runAsync(() => authService.logout(streakService: streakService));
      await tester.runAsync(() => authService.signUp(
            name: 'User B',
            email: 'b@maxxi.fit',
            password: 'Password123!',
            streakService: streakService,
          ));

      expect(streakService.streakCount, 0);
      expect(streakService.isCompletedToday, isFalse);
      expect(streakService.checkIns, isEmpty);

      // Verify HistoryScreen shows 0 workouts & empty prompt for User B
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsAtLeastNWidgets(2));
      await tester.scrollUntilVisible(
        find.textContaining('No workouts recorded yet.'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('No workouts recorded yet.'), findsOneWidget);

      // Verify StrengthGraphsScreen shows empty state (0 kg) for User B
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: streakService,
          child: const MaterialApp(home: StrengthGraphsScreen()),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('0 Logged'), findsOneWidget);
      expect(find.text('0 kg'), findsAtLeastNWidgets(2));
      expect(find.text('85.0 kg'), findsNothing);
      expect(find.text('78.0 kg'), findsNothing);
    });
  });
}
