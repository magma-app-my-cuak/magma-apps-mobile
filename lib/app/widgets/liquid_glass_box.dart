import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Varian Liquid Glass selaras dengan `magma-apps-fe/app/globals.css`:
/// - [panel] -> `.cuak-glass-panel`
/// - [pill] -> `.cuak-glass-pill`
/// - [card] -> `.cuak-liquid-glass`
/// - [subCard] -> `.cuak-liquid-glass-sub`
/// - [button] -> `.cuak-liquid-btn`
/// - [embossedCard] -> kartu kaca emboss 3D (highlight kiri-atas + shadow kanan-bawah)
enum LiquidGlassVariant { panel, pill, card, subCard, button, embossedCard }

/// Melukis rim kaca diagonal dengan kilau specular tajam di sudut kiri atas
/// dan kanan bawah (atau bevel emboss saat [embossed] bernilai true).
class _LiquidGlassRimPainter extends CustomPainter {
  const _LiquidGlassRimPainter({
    required this.borderRadius,
    required this.rimWidth,
    required this.isDark,
    this.tintColor,
    this.embossed = false,
  });

  final BorderRadius borderRadius;
  final double rimWidth;
  final bool isDark;
  final Color? tintColor;
  final bool embossed;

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

    final colors = embossed
        ? (isDark
            ? [
                Colors.white.withValues(alpha: 0.30),
                Colors.white.withValues(alpha: 0.08),
                Colors.black.withValues(alpha: 0.36),
                Colors.black.withValues(alpha: 0.55),
              ]
            : [
                Colors.white,
                Colors.white.withValues(alpha: 0.55),
                CuakColors.navy.withValues(alpha: 0.14),
                CuakColors.navy.withValues(alpha: 0.20),
              ])
        : (isDark
            ? [
                Colors.white.withValues(alpha: 0.62),
                Colors.white.withValues(alpha: 0.10),
                tintColor?.withValues(alpha: 0.24) ??
                    Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.42),
              ]
            : [
                Colors.white.withValues(alpha: 0.96),
                Colors.white.withValues(alpha: 0.34),
                tintColor?.withValues(alpha: 0.22) ??
                    Colors.white.withValues(alpha: 0.72),
                Colors.white.withValues(alpha: 0.88),
              ]);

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
  bool shouldRepaint(covariant _LiquidGlassRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.rimWidth != rimWidth ||
        oldDelegate.isDark != isDark ||
        oldDelegate.tintColor != tintColor ||
        oldDelegate.embossed != embossed;
  }
}

/// Container kaca transparan bergaya Liquid Glass yang di-port dari
/// `magma-apps-fe/app/globals.css`.
class LiquidGlassBox extends StatelessWidget {
  const LiquidGlassBox({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.card,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.blurSigma,
    this.dark,
    this.showTopHighlight = true,
    this.shadows,
    this.padding,
    this.tintColor,
    this.cornerAccentColor,
    this.cornerAccentAlpha,
    this.cornerAccentRadius,
    this.rimWidth = 1.25,
    this.borderColor,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius borderRadius;
  final double? blurSigma;
  final bool? dark;
  final bool showTopHighlight;
  final List<BoxShadow>? shadows;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final Color? cornerAccentColor;
  final double? cornerAccentAlpha;
  final double? cornerAccentRadius;
  final double rimWidth;
  final Color? borderColor;

  /// Gradien status lembut di pojok kanan atas card tanpa mengganggu visibilitas teks.
  static RadialGradient cornerAccentGradient(
    Color color, {
    required bool isDark,
    double? peakAlpha,
    double radius = 0.62,
  }) {
    final peak = peakAlpha ?? (isDark ? 0.24 : 0.26);
    return RadialGradient(
      center: const Alignment(1.0, -1.0),
      radius: radius,
      stops: const [0.0, 0.36, 1.0],
      colors: [
        color.withValues(alpha: peak),
        color.withValues(alpha: peak * 0.32),
        Colors.transparent,
      ],
    );
  }

  double get _resolvedBlur =>
      blurSigma ??
      switch (variant) {
        LiquidGlassVariant.panel => 28,
        LiquidGlassVariant.pill => 24,
        LiquidGlassVariant.card => 22,
        LiquidGlassVariant.subCard => 12,
        LiquidGlassVariant.button => 9,
        LiquidGlassVariant.embossedCard => 14,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = dark ?? CuakColors.isDark(context);
    final isEmbossed = variant == LiquidGlassVariant.embossedCard;

    final (
      List<Color> gradientColors,
      List<double> gradientStops,
      Alignment begin,
      Alignment end,
      List<BoxShadow> defaultShadows,
    ) = switch (variant) {
      LiquidGlassVariant.panel => (
          isDark
              ? const [Color(0xB3161C2B), Color(0x940E131F)]
              : const [Color(0xB8FFFFFF), Color(0x8CF4F7FE)],
          const [0.0, 1.0],
          Alignment.topLeft,
          const Alignment(0.75, 1.0),
          isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.40),
                    blurRadius: 36,
                    spreadRadius: -6,
                    offset: const Offset(0, 14),
                  ),
                ]
              : [
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.24),
                    blurRadius: 36,
                    spreadRadius: -8,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.10),
                    blurRadius: 14,
                    spreadRadius: -4,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
      LiquidGlassVariant.pill => (
          isDark
              ? const [Color(0xB8181E2E), Color(0x96101522)]
              : const [Color(0xBFFFFFFF), Color(0x94F5F8FE)],
          const [0.0, 1.0],
          Alignment.topLeft,
          const Alignment(0.75, 1.0),
          isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.40),
                    blurRadius: 30,
                    spreadRadius: -6,
                    offset: const Offset(0, 10),
                  ),
                ]
              : [
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.22),
                    blurRadius: 30,
                    spreadRadius: -8,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.10),
                    blurRadius: 12,
                    spreadRadius: -2,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
      LiquidGlassVariant.card => (
          isDark
              ? const [Color(0xB81A2030), Color(0x94121724), Color(0xB0141A28)]
              : const [Color(0xD4FFFFFF), Color(0x8CF6F9FF), Color(0xADFFFFFF)],
          const [0.0, 0.55, 1.0],
          Alignment.topLeft,
          const Alignment(0.75, 1.0),
          isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.34),
                    blurRadius: 28,
                    spreadRadius: -6,
                    offset: const Offset(0, 10),
                  ),
                ]
              : [
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.14),
                    blurRadius: 28,
                    spreadRadius: -10,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.06),
                    blurRadius: 8,
                    spreadRadius: -2,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
      LiquidGlassVariant.subCard => (
          isDark
              ? const [Color(0x991E2538), Color(0x7A131826)]
              : const [Color(0xC2FFFFFF), Color(0x7AF3F7FE)],
          const [0.0, 1.0],
          Alignment.topLeft,
          const Alignment(0.55, 1.0),
          isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 10,
                    spreadRadius: -2,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.06),
                    blurRadius: 8,
                    spreadRadius: -2,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
      LiquidGlassVariant.button => (
          isDark
              ? const [Color(0x4A20283B), Color(0x24121726), Color(0x381A2030)]
              : const [Color(0x38FFFFFF), Color(0x14FFFFFF), Color(0x29FFFFFF)],
          const [0.0, 0.52, 1.0],
          Alignment.topLeft,
          const Alignment(0.6, 1.0),
          isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 12,
                    blurStyle: BlurStyle.outer,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.14),
                    blurRadius: 10,
                    blurStyle: BlurStyle.outer,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
      LiquidGlassVariant.embossedCard => (
          isDark
              ? const [Color(0xEB1E263A), Color(0xE0141A29), Color(0xE8182032)]
              : const [Color(0xF5FFFFFF), Color(0xEBF4F7FC), Color(0xF0FFFFFF)],
          const [0.0, 0.52, 1.0],
          Alignment.topLeft,
          Alignment.bottomRight,
          isDark
              ? [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.09),
                    blurRadius: 8,
                    offset: const Offset(-2, -2),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.52),
                    blurRadius: 18,
                    spreadRadius: -2,
                    offset: const Offset(4, 8),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.96),
                    blurRadius: 10,
                    offset: const Offset(-3, -3),
                  ),
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.16),
                    blurRadius: 18,
                    spreadRadius: -3,
                    offset: const Offset(4, 7),
                  ),
                  BoxShadow(
                    color: CuakColors.navy.withValues(alpha: 0.08),
                    blurRadius: 5,
                    offset: const Offset(1, 2),
                  ),
                ],
        ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows ?? defaultShadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: _resolvedBlur,
            sigmaY: _resolvedBlur,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    gradient: LinearGradient(
                      begin: begin,
                      end: end,
                      colors: gradientColors,
                      stops: gradientStops,
                    ),
                    border: borderColor != null
                        ? Border.all(color: borderColor!, width: rimWidth)
                        : variant == LiquidGlassVariant.button && !isDark
                            ? Border.all(
                                color: Colors.white.withValues(alpha: 0.90),
                                width: 1.0,
                              )
                            : null,
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.42, 1.0],
                        colors: isDark
                            ? [
                                Colors.white.withValues(
                                  alpha: variant == LiquidGlassVariant.button
                                      ? 0.10
                                      : 0.14,
                                ),
                                Colors.white.withValues(alpha: 0.03),
                                Colors.transparent,
                              ]
                            : [
                                Colors.white.withValues(
                                  alpha: variant == LiquidGlassVariant.button
                                      ? 0.24
                                      : 0.52,
                                ),
                                Colors.white.withValues(
                                  alpha: variant == LiquidGlassVariant.button
                                      ? 0.03
                                      : 0.08,
                                ),
                                Colors.transparent,
                              ],
                      ),
                    ),
                  ),
                ),
              ),
              if (cornerAccentColor != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: borderRadius,
                        gradient: cornerAccentGradient(
                          cornerAccentColor!,
                          isDark: isDark,
                          peakAlpha: cornerAccentAlpha,
                          radius: cornerAccentRadius ?? 0.62,
                        ),
                      ),
                    ),
                  ),
                ),
              if (showTopHighlight)
                Positioned(
                  top: 0,
                  left: 22,
                  right: 22,
                  height: 1.2,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            isDark
                                ? Colors.white.withValues(alpha: 0.55)
                                : Colors.white.withValues(alpha: 0.96),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (borderColor == null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _LiquidGlassRimPainter(
                        borderRadius: borderRadius,
                        rimWidth: rimWidth,
                        isDark: isDark,
                        tintColor: tintColor,
                        embossed: isEmbossed,
                      ),
                    ),
                  ),
                ),
              if (padding != null)
                Padding(padding: padding!, child: child)
              else
                child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Latar belakang bersih selaras `magma-apps-fe/app/globals.css` (`#f8f9fc` → `#f1f3f8`).
class LiquidGlassBackdrop extends StatelessWidget {
  const LiquidGlassBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF101520), Color(0xFF0B0F18)]
              : const [Color(0xFFF8F9FC), Color(0xFFF1F3F8)],
        ),
      ),
      child: child,
    );
  }
}

/// AppBar transparan bergaya `.cuak-glass-panel` dari `magma-apps-fe`.
class LiquidGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LiquidGlassAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
  });

  final Widget title;
  final List<Widget>? actions;
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);
    final foreground = isDark ? CuakColors.darkText : CuakColors.navy;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [
                      Color(0xC2161C2B),
                      Color(0xA60E131F),
                    ]
                  : const [
                      Color(0xC4FFFFFF),
                      Color(0x9EF4F7FE),
                    ],
            ),
            border: Border(
              bottom: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.78),
                width: 1.0,
              ),
            ),
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            foregroundColor: foreground,
            leading: leading,
            title: title,
            actions: actions,
          ),
        ),
      ),
    );
  }
}

/// Kartu Liquid Glass reusable (`.cuak-liquid-glass`) untuk item konten di seluruh layar.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.card,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.blurSigma,
    this.padding,
    this.borderColor,
    this.tintColor,
    this.cornerAccentColor,
    this.cornerAccentAlpha,
    this.cornerAccentRadius,
    this.rimWidth = 1.15,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius borderRadius;
  final double? blurSigma;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final Color? tintColor;
  final Color? cornerAccentColor;
  final double? cornerAccentAlpha;
  final double? cornerAccentRadius;
  final double rimWidth;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      variant: variant,
      borderRadius: borderRadius,
      blurSigma: blurSigma,
      padding: padding,
      borderColor: borderColor,
      tintColor: tintColor,
      cornerAccentColor: cornerAccentColor,
      cornerAccentAlpha: cornerAccentAlpha,
      cornerAccentRadius: cornerAccentRadius,
      rimWidth: rimWidth,
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}

/// Model opsi untuk [LiquidGlassSegmentControl].
@immutable
class LiquidGlassSegmentOption<T> {
  const LiquidGlassSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Kontrol filter tab pill cekung (`.cuak-glass-inset`) dengan indikator aktif
/// putih timbul (`.cuak-liquid-btn`) selaras dengan `magma-apps-fe`.
class LiquidGlassSegmentControl<T> extends StatelessWidget {
  const LiquidGlassSegmentControl({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
  });

  final List<LiquidGlassSegmentOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);
    final count = options.length;
    final foundIndex = options.indexWhere((o) => o.value == selectedValue);
    final selectedIndex = foundIndex >= 0 ? foundIndex : 0;
    final alignX =
        count <= 1 ? 0.0 : -1.0 + (2.0 * selectedIndex / (count - 1));

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: isDark
              ? Colors.black.withValues(alpha: 0.28)
              : const Color(0x0D111A4A),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0x66000000), Color(0x14FFFFFF)]
                : const [Color(0x14111A4A), Color(0x66FFFFFF)],
          ),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : CuakColors.navy.withValues(alpha: 0.09),
            width: 1.0,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.85),
                    blurRadius: 1,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              if (count > 0)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return AnimatedAlign(
                        alignment: Alignment(alignX, 0),
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: SizedBox(
                          width: constraints.maxWidth / count,
                          height: double.infinity,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  CuakColors.primary,
                                  CuakColors.primaryStrong,
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(
                                  alpha: isDark ? 0.28 : 0.45,
                                ),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: CuakColors.primaryStrong.withValues(
                                    alpha: isDark ? 0.36 : 0.30,
                                  ),
                                  blurRadius: 10,
                                  spreadRadius: -2,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: _SegmentOptionTile(
                        option: options[i],
                        selected: i == selectedIndex,
                        isDark: isDark,
                        onTap: () {
                          if (i != selectedIndex) {
                            HapticFeedback.selectionClick();
                            onChanged(options[i].value);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentOptionTile<T> extends StatelessWidget {
  const _SegmentOptionTile({
    required this.option,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final LiquidGlassSegmentOption<T> option;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Colors.white
        : (isDark ? CuakColors.darkText : CuakColors.navy);

    return Semantics(
      selected: selected,
      button: true,
      label: option.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (option.icon != null) ...[
                    Icon(option.icon, size: 16, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
