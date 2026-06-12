import 'package:flutter/material.dart';

class FluidNavBar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onChange;
  final List<String> labels;
  final List<IconData> icons;
  final List<int> badgeCounts;
  // Optional per-tab badge colors; defaults to red when null or index out of range
  final List<Color?> badgeColors;

  const FluidNavBar({
    super.key,
    required this.selectedIndex,
    required this.onChange,
    required this.labels,
    required this.icons,
    this.badgeCounts = const [],
    this.badgeColors = const [],
  });

  static const Color barColor = Color(0xFF1E293B); // Primary Surface
  static const Color accentColor = Color(0xFF60A5FA); // Floating Bubble Color
  static const Color inactiveIconColor = Color(0xFF94A3B8); // Muted Color

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double tabWidth = screenWidth / icons.length;
    // Calculate the exact X center of the currently active tab
    final double targetX = (selectedIndex * tabWidth) + (tabWidth / 2);

    return SizedBox(
      height: 90, // Total height including the floating bubble
      child: Stack(
        children: [
          // 🚀 1. THE ANIMATED SVG-STYLE BACKGROUND NOTCH
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 70, // Height of the actual bar
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: targetX, end: targetX),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, animatedX, child) {
                return CustomPaint(
                  painter: _NotchPainter(notchCenter: animatedX, barColor: barColor),
                );
              },
            ),
          ),

          // 🚀 2. THE INACTIVE TABS & LABELS
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 70,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(icons.length, (index) {
                final bool isActive = selectedIndex == index;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Feedback.forTap(context);
                    onChange(index);
                  },
                  child: SizedBox(
                    width: tabWidth,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Fade out the icon if it's active (because it's in the bubble now)
                        AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: isActive ? 0.0 : 1.0,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(icons[index], color: inactiveIconColor, size: 24),
                              if (index < badgeCounts.length && badgeCounts[index] > 0)
                                Positioned(
                                  top: -5,
                                  right: -8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (index < badgeColors.length &&
                                              badgeColors[index] != null)
                                          ? badgeColors[index]!
                                          : Colors.redAccent,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: const Color(0xFF1E293B),
                                          width: 1.5),
                                    ),
                                    child: Text(
                                      badgeCounts[index] > 99
                                          ? '99+'
                                          : '${badgeCounts[index]}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Label changes color when active
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            color: isActive ? accentColor : inactiveIconColor,
                            fontSize: 12,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                          ),
                          child: Text(labels[index]),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),

          // 🚀 3. THE SLIDING FLOATING BUBBLE (ACTIVE ICON)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            // 28 is half the width of the bubble (56/2) to center it perfectly
            left: targetX - 28, 
            top: 0, // Sits exactly at the top of the Stack (elevated)
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.4),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                // AnimatedSwitcher smoothly crossfades the icon when changing tabs
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Icon(
                    icons[selectedIndex],
                    key: ValueKey<int>(selectedIndex),
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 🚀 THE CUSTOM PAINTER (THE BEZIER CURVE MATH)
// This exactly replicates the SVG path notch with convex/concave shoulders.
// ============================================================================
class _NotchPainter extends CustomPainter {
  final double notchCenter;
  final Color barColor;

  _NotchPainter({required this.notchCenter, required this.barColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = barColor
      ..style = PaintingStyle.fill;

    final path = Path();

    // Configuration for the notch dimensions
    const double notchWidth = 70.0;
    const double notchDepth = 35.0; // How deep the bite is
    const double shoulderSpread = 25.0; // How wide the convex curve spreads

    final double left = notchCenter - (notchWidth / 2);
    final double right = notchCenter + (notchWidth / 2);

    // 1. Start at top-left, slightly rounded corner
    path.moveTo(0, 15);
    path.quadraticBezierTo(0, 0, 15, 0);

    // 2. Draw straight line to the start of the left shoulder
    path.lineTo(left - shoulderSpread, 0);

    // 3. Left Shoulder (Convex curve bending downward)
    path.cubicTo(
      left - (shoulderSpread / 2), 0,            // Control point 1
      left, notchDepth * 0.1,                   // Control point 2
      left, notchDepth * 0.5,                   // End point (midway down)
    );

    // 4. The Bottom Dip (Concave curve)
    path.cubicTo(
      left, notchDepth * 0.9,                   // Control point 1
      notchCenter - 10, notchDepth,             // Control point 2
      notchCenter, notchDepth,                  // End point (bottom dead center)
    );
    path.cubicTo(
      notchCenter + 10, notchDepth,             // Control point 1
      right, notchDepth * 0.9,                  // Control point 2
      right, notchDepth * 0.5,                  // End point (midway up)
    );

    // 5. Right Shoulder (Convex curve bending back upward)
    path.cubicTo(
      right, notchDepth * 0.1,                  // Control point 1
      right + (shoulderSpread / 2), 0,          // Control point 2
      right + shoulderSpread, 0,                // End point (back to flat top)
    );

    // 6. Draw straight line to top-right corner
    path.lineTo(size.width - 15, 0);
    path.quadraticBezierTo(size.width, 0, size.width, 15);

    // 7. Draw the rest of the bar (right, bottom, left)
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    // 8. Add a subtle shadow beneath the bar
    canvas.drawShadow(path, Colors.black, 15, true);
    
    // 9. Draw the actual shape
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _NotchPainter oldDelegate) {
    // Repaint ONLY if the animated X position changes
    return oldDelegate.notchCenter != notchCenter;
  }
}