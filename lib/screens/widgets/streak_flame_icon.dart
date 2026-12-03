import 'package:flutter/material.dart';

/// Vector-rendered streak flame matching the Android widget drawables:
/// - Incomplete / at-risk: muted gray-white flame with a red `!` alert badge
/// - Completed today: vibrant lit orange & gold flame
class StreakFlameIcon extends StatelessWidget {
  final bool isCompleted;
  final double size;

  const StreakFlameIcon({
    super.key,
    required this.isCompleted,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StreakFlamePainter(isCompleted: isCompleted),
      ),
    );
  }
}

class _StreakFlamePainter extends CustomPainter {
  final bool isCompleted;

  const _StreakFlamePainter({required this.isCompleted});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    // Outer flame silhouette
    final outerPath = Path()
      ..moveTo(12.2, 2.2)
      ..cubicTo(12.2, 2.2, 16.6, 5.7, 16.6, 9.8)
      ..cubicTo(16.6, 11.2, 16.0, 12.3, 16.0, 12.3)
      ..cubicTo(17.1, 11.7, 17.9, 10.3, 18.1, 9.0)
      ..cubicTo(19.4, 10.5, 20.1, 12.4, 20.1, 14.4)
      ..cubicTo(20.1, 18.8, 16.5, 22.0, 12.0, 22.0)
      ..cubicTo(7.5, 22.0, 3.9, 18.8, 3.9, 14.4)
      ..cubicTo(3.9, 11.9, 5.0, 9.5, 6.8, 7.9)
      ..cubicTo(6.8, 9.4, 7.5, 10.6, 8.4, 11.2)
      ..cubicTo(8.2, 7.3, 10.5, 4.0, 12.2, 2.2)
      ..close();

    final outerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isCompleted ? const Color(0xFFFF6B00) : const Color(0xFF94A3B8);
    canvas.drawPath(outerPath, outerPaint);

    if (!isCompleted) {
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0xFF475569);
      canvas.drawPath(outerPath, strokePaint);
    }

    // Inner core flame
    final innerPath = Path()
      ..moveTo(12.1, 10.3)
      ..cubicTo(12.1, 10.3, 14.9, 12.5, 14.9, 15.5)
      ..cubicTo(14.9, 18.0, 13.5, 19.9, 11.7, 19.9)
      ..cubicTo(9.9, 19.9, 8.5, 18.3, 8.5, 16.0)
      ..cubicTo(8.5, 13.9, 10.2, 11.8, 12.1, 10.3)
      ..close();

    final innerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isCompleted ? const Color(0xFFFFD60A) : const Color(0xFFE2E8F0);
    canvas.drawPath(innerPath, innerPaint);

    // Red `!` alert badge on bottom-right when incomplete
    if (!isCompleted) {
      final badgePaint = Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFFF2D2D);
      canvas.drawCircle(const Offset(18.2, 18.0), 4.8, badgePaint);

      final exMarkPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.white;
      // Exclamation bar
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(17.55, 14.9, 1.3, 3.8),
          const Radius.circular(0.65),
        ),
        exMarkPaint,
      );
      // Exclamation dot
      canvas.drawCircle(const Offset(18.2, 19.9), 0.75, exMarkPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StreakFlamePainter oldDelegate) {
    return oldDelegate.isCompleted != isCompleted;
  }
}

