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
    // Strict 2:1 Aspect Ratio with Duolingo-style large pill corners (24dp / ~42px)
    final isLevel5 = config.level == RageLevel.level5;
    final isCompleted = config.level == RageLevel.completed;

    return AspectRatio(
      aspectRatio: 2.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isLevel5 ? null : config.backgroundColor,
            gradient: isLevel5 && config.gradientEndColor != null
                ? LinearGradient(
                    colors: [config.backgroundColor, config.gradientEndColor!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Base Layer: Background asset scaled cleanly with centerCrop (BoxFit.cover)
                Image.asset(
                  config.bgAssetPath,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(color: config.backgroundColor);
                  },
                ),

                // 2. Zones 2 & 3: Middle-Left Caption + Larger Bottom-Right Character (~46% width)
                Row(
                  children: [
                    // Zone 2: Middle-Left Caption Text (compact ~23% smaller font, generous breathing room)
                    Expanded(
                      flex: 108,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 10, 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isCompleted
                                  ? 'SAFE'
                                  : 'LVL ${config.levelNumber}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black87,
                                    blurRadius: 4,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              config.statusText,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                                shadows: [
                                  Shadow(
                                    color: Colors.black,
                                    blurRadius: 6,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Zone 3: Bottom-Right Character Layer (~46% width, flush bottom, center-right)
                    Expanded(
                      flex: 92,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6, right: 6),
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Image.asset(
                            config.characterAssetPath,
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomRight,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.fitness_center,
                                size: 48,
                                color: Colors.white70,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Zone 1: Top-Center Dynamic Streak Count & Fire Icon (layered cleanly above character)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          '🔥',
                          style: TextStyle(
                            fontSize: 16,
                            shadows: [
                              Shadow(
                                color: Colors.black87,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$streakCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                            shadows: [
                              Shadow(
                                color: Colors.black87,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                              Shadow(
                                color: Colors.black,
                                blurRadius: 3,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
