import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reprage/models/escalation_level.dart';
import 'package:reprage/core/constants/app_constants.dart';
import 'package:reprage/screens/widgets/streak_widget_preview.dart';

void main() {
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

    test('Level 5 between 8:00 PM and 9:59 PM (20:00 - 21:59)', () {
      final now = DateTime(2026, 11, 26, 20, 30);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level5);
      expect(config.statusText, 'GO TO THE GYM NOW!');
      expect(config.colorHex, '#7F1D1D');
    });

    test('Level 6 between 10:00 PM and 11:59 PM (22:00 - 23:59)', () {
      final now = DateTime(2026, 11, 26, 22, 10);
      final config = EscalationConfig.calculate(
        isCompletedToday: false,
        now: now,
        startHour: 16,
      );
      expect(config.level, RageLevel.level6);
      expect(config.statusText, 'STREAK IS ON FIRE!');
      expect(config.colorHex, '#1C0A00');
      expect(config.gradientHex, '#EA580C');
    });
  });

  group('RepRage Workout Categories', () {
    test('Categories map to expected display names', () {
      expect(WorkoutCategory.strength.displayName, 'Strength');
      expect(WorkoutCategory.cardio.displayName, 'Cardio');
      expect(WorkoutCategory.core.displayName, 'Core / Abs');
      expect(WorkoutCategory.walk.displayName, 'Mobility / Walk');
    });
  });

  group('4x2 Widget Preview Smoke Test', () {
    testWidgets('Renders streak count and status text cleanly',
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
    });
  });
}
