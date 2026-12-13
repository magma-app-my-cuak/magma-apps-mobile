import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Model destinasi untuk [LiquidGlassNavBar].
@immutable
class LiquidGlassNavDestination {
  const LiquidGlassNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _NavRimPainter extends CustomPainter {
  const _NavRimPainter({
    required this.borderRadius,
    required this.rimWidth,
    required this.colors,
  });

  final BorderRadius borderRadius;
  final double rimWidth;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || rimWidth <= 0) return;
    final inset = rimWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - rimWidth).clamp(0.0, size.width),
      (size.height - rimWidth).clamp(0.0, size.height),
    );
    final rrect = borderRadius.toRRect(rect);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.34, 0.68, 1.0],
        colors: colors,
      ).createShader(Offset.zero & size);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _NavRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.rimWidth != rimWidth ||
        oldDelegate.colors != colors;
  }
}

/// Floating bottom navigation bar Liquid Glass netral dengan diagonal specular
/// rim, optical blur, dan lensa aktif yang bergeser halus (adaptif Light & Dark).
class LiquidGlassNavBar extends StatelessWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<LiquidGlassNavDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);
    final count = destinations.length;
    final safeIndex = count == 0 ? 0 : selectedIndex.clamp(0, count - 1);
    final alignX = count <= 1 ? 0.0 : -1.0 + (2.0 * safeIndex / (count - 1));
    const outerRadius = BorderRadius.all(Radius.circular(34));
    const lensRadius = BorderRadius.all(Radius.circular(29));

    final outerRimColors = isDark
        ? [
            Colors.white.withValues(alpha: 0.65),
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.45),
          ]
        : [
            Colors.white.withValues(alpha: 0.96),
            Colors.white.withValues(alpha: 0.35),
            Colors.black.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.85),
          ];

    final lensRimColors = [
      Colors.white.withValues(alpha: 0.72),
      Colors.white.withValues(alpha: 0.18),
      Colors.white.withValues(alpha: 0.12),
      Colors.white.withValues(alpha: 0.46),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: outerRadius,
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.38),
                      blurRadius: 24,
                      spreadRadius: -6,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: CuakColors.navy.withValues(alpha: 0.14),
                      blurRadius: 24,
                      spreadRadius: -8,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: CuakColors.navy.withValues(alpha: 0.06),
                      blurRadius: 8,
                      spreadRadius: -2,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: outerRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: SizedBox(
                height: 68,
                child: Stack(
                  children: [
                    // 1. Base liquid glass fill sangat transparan agar latar tembus
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: outerRadius,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: const Alignment(0.75, 1.0),
                            colors: isDark
                                ? const [
                                    Color(0x40141926),
                                    Color(0x240B0F1A),
                                  ]
                                : const [
                                    Color(0x2EFFFFFF),
                                    Color(0x14EEF3FB),
                                  ],
                            stops: const [0.0, 1.0],
                          ),
                        ),
                      ),
                    ),

                    // 2. Specular sheen overlay ringan agar pusat tetap bening
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: outerRadius,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              stops: const [0.0, 0.40, 1.0],
                              colors: isDark
                                  ? [
                                      Colors.white.withValues(alpha: 0.14),
                                      Colors.white.withValues(alpha: 0.03),
                                      Colors.transparent,
                                    ]
                                  : [
                                      Colors.white.withValues(alpha: 0.26),
                                      Colors.white.withValues(alpha: 0.04),
                                      Colors.transparent,
                                    ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 2b. Top specular glass glint
                    Positioned(
                      top: 0,
                      left: 26,
                      right: 26,
                      height: 1.3,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(
                                  alpha: isDark ? 0.55 : 0.92,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 3. Outer diagonal specular rim
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _NavRimPainter(
                            borderRadius: outerRadius,
                            rimWidth: 1.4,
                            colors: outerRimColors,
                          ),
                        ),
                      ),
                    ),

                    // 4. Sliding orange liquid-glass active lens
                    if (count > 0)
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return AnimatedAlign(
                                alignment: Alignment(alignX, 0),
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                child: SizedBox(
                                  width: constraints.maxWidth / count,
                                  height: double.infinity,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: lensRadius,
                                            gradient: const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                CuakColors.primary,
                                                CuakColors.primaryStrong,
                                              ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: CuakColors.primaryStrong
                                                    .withValues(
                                                  alpha: isDark ? 0.42 : 0.34,
                                                ),
                                                blurRadius: 14,
                                                spreadRadius: -2,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              borderRadius: lensRadius,
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                stops: const [0.0, 0.48, 1.0],
                                                colors: [
                                                  Colors.white.withValues(
                                                    alpha: 0.28,
                                                  ),
                                                  Colors.white.withValues(
                                                    alpha: 0.06,
                                                  ),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: CustomPaint(
                                            painter: _NavRimPainter(
                                              borderRadius: lensRadius,
                                              rimWidth: 1.15,
                                              colors: lensRimColors,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    // 5. Navigation items
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Row(
                        children: [
                          for (var index = 0; index < count; index++)
                            Expanded(
                              child: _NavBarItem(
                                destination: destinations[index],
                                isSelected: index == safeIndex,
                                isDark: isDark,
                                onTap: () {
                                  if (index != safeIndex) {
                                    HapticFeedback.selectionClick();
                                  }
                                  onDestinationSelected(index);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.destination,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  final LiquidGlassNavDestination destination;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isSelected
        ? Colors.white
        : (isDark
            ? Colors.white.withValues(alpha: 0.78)
            : CuakColors.obsidian.withValues(alpha: 0.80));

    return Semantics(
      selected: isSelected,
      button: true,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Icon(
                  isSelected ? destination.selectedIcon : destination.icon,
                  size: 22,
                  color: foregroundColor,
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: 0.1,
                      color: foregroundColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
