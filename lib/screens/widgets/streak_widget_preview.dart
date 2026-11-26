import 'package:flutter/material.dart';
import '../../models/escalation_level.dart';

class StreakWidgetPreview extends StatelessWidget {
  final int streakCount;
  final EscalationConfig config;
  final VoidCallback? onTap;

  const StreakWidgetPreview({
    super.key,
    required this.streakCount,
    required this.config,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // 4x2 Widget representation: rounded corners (20dp), no glow/neon, clean layout
    final isLevel6 = config.level == RageLevel.level6;

    final decoration = BoxDecoration(
      color: isLevel6 ? null : config.backgroundColor,
      gradient: isLevel6
          ? const LinearGradient(
              colors: [Color(0xFF1C0A00), Color(0xFFEA580C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      borderRadius: BorderRadius.circular(20),
      // STRICT: Clean rounded corners (20dp radius), NO outer glow, NO neon borders
      boxShadow: const [
        BoxShadow(
          color: Colors.black45,
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 140,
        width: double.infinity,
        decoration: decoration,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left Content: Flame + Streak count on top, short status quote below
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top: Flame icon + large bold Streak Number
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '🔥',
                        style: TextStyle(fontSize: 26),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$streakCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          config.level == RageLevel.completed
                              ? 'SAFE'
                              : 'LVL ${config.levelNumber}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Left Side: Short status quote (2 lines max, bold white text)
                  Text(
                    config.statusText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),

                  // Subtext prompt
                  Text(
                    config.subText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // Right Side: Transparent PNG of the 3D character (max_level_X.png)
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 112,
                  child: Image.asset(
                    config.assetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.fitness_center,
                        size: 64,
                        color: Colors.white70,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
