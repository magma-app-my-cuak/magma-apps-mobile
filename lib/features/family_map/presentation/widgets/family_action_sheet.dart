import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/family_entities.dart';
import 'status_badge.dart';

class FamilyActionSheet extends StatefulWidget {
  const FamilyActionSheet({
    super.key,
    required this.sortedMembers,
    required this.respondedSafeCount,
    required this.isCoordinator,
    required this.onSafeCheckIn,
    required this.onTriggerSos,
    required this.onSendPing,
    required this.onTapMember,
    required this.onOpenLayers,
    required this.onUpdateGps,
  });

  static const double defaultExtent = 0.375;

  final List<FamilyMember> sortedMembers;
  final int respondedSafeCount;
  final bool isCoordinator;
  final VoidCallback onSafeCheckIn;
  final VoidCallback onTriggerSos;
  final VoidCallback onSendPing;
  final ValueChanged<FamilyMember> onTapMember;
  final VoidCallback onOpenLayers;
  final VoidCallback onUpdateGps;

  @override
  State<FamilyActionSheet> createState() => _FamilyActionSheetState();
}

class _FamilyActionSheetState extends State<FamilyActionSheet> {
  double _sheetExtent = FamilyActionSheet.defaultExtent;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = CuakColors.mutedFor(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hideMapButtons = _sheetExtent > 0.68;

    return LayoutBuilder(
      builder: (context, constraints) {
        final sheetTopFromBottom = _sheetExtent * constraints.maxHeight;
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: sheetTopFromBottom + 8,
              child: IgnorePointer(
                ignoring: hideMapButtons,
                child: AnimatedOpacity(
                  opacity: hideMapButtons ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  child: Center(
                    child: _FloatingAmanSosMetaball(
                      onSafeCheckIn: widget.onSafeCheckIn,
                      onTriggerSos: widget.onTriggerSos,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: sheetTopFromBottom + 114,
              child: IgnorePointer(
                ignoring: hideMapButtons,
                child: AnimatedOpacity(
                  opacity: hideMapButtons ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SheetMapIconButton(
                        icon: Icons.layers_rounded,
                        tooltip: 'Layer Peta MAGMA',
                        onTap: widget.onOpenLayers,
                      ),
                      const SizedBox(height: 8),
                      _SheetMapIconButton(
                        icon: Icons.my_location_rounded,
                        tooltip: 'Perbarui GPS Saya',
                        onTap: widget.onUpdateGps,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (notification) {
                if ((notification.extent - _sheetExtent).abs() > 0.001) {
                  setState(() => _sheetExtent = notification.extent);
                }
                return false;
              },
              child: DraggableScrollableSheet(
                initialChildSize: FamilyActionSheet.defaultExtent,
                minChildSize: FamilyActionSheet.defaultExtent,
                maxChildSize: 0.78,
                snap: true,
                builder: (context, scrollController) {
                  final isDark = brightness == Brightness.dark;
                  final handleColor = isDark
                      ? Colors.white.withValues(alpha: 0.28)
                      : Colors.black.withValues(alpha: 0.16);

                  return LiquidGlassBox(
                    variant: LiquidGlassVariant.panel,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    shadows: [
                      BoxShadow(
                        color: CuakColors.navy.withValues(alpha: 0.22),
                        blurRadius: 32,
                        offset: const Offset(0, -6),
                      ),
                    ],
                    child: Material(
                      type: MaterialType.transparency,
                      child: CustomScrollView(
                        controller: scrollController,
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                              child: Column(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: handleColor,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Anggota Keluarga (${widget.sortedMembers.length})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                            ),
                                          ),
                                          Text(
                                            '${widget.respondedSafeCount} dari ${widget.sortedMembers.length} konfirmasi aman · Ketuk peta utk cek KRB',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (widget.isCoordinator)
                                      TextButton.icon(
                                        onPressed: widget.onSendPing,
                                        icon: Icon(
                                          Icons.campaign_rounded,
                                          size: 18,
                                          color:
                                              CuakColors.primaryInkFor(context),
                                        ),
                                        label: Text(
                                          'Ping',
                                          style: TextStyle(
                                            color: CuakColors.primaryInkFor(
                                              context,
                                            ),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding:
                              EdgeInsets.fromLTRB(16, 4, 16, 20 + bottomInset),
                          sliver: SliverList.separated(
                            itemCount: widget.sortedMembers.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final m = widget.sortedMembers[index];
                              final avatarColor =
                                  MemberStatusBadge.avatarBackgroundFor(
                                m.displayStatus,
                              );
                              final avatarForegroundColor =
                                  MemberStatusBadge.avatarForegroundFor(
                                m.displayStatus,
                              );
                              final isSos =
                                  m.displayStatus == MemberDisplayStatus.sos;
                              final sosBorderColor =
                                  brightness == Brightness.dark
                                      ? CuakColors.darkSos
                                      : CuakColors.sos;
                              final (statusAccent, statusPeakAlpha) =
                                  switch (m.displayStatus) {
                                MemberDisplayStatus.safe => (
                                    isDark
                                        ? CuakColors.darkSafe
                                        : const Color(0xFF34D399),
                                    isDark ? 0.30 : 0.38,
                                  ),
                                MemberDisplayStatus.attention => (
                                    CuakColors.warnFor(context),
                                    isDark ? 0.26 : 0.24,
                                  ),
                                MemberDisplayStatus.sos => (
                                    CuakColors.sosFor(context),
                                    isDark ? 0.28 : 0.24,
                                  ),
                                MemberDisplayStatus.offline => (
                                    CuakColors.offlineFor(context),
                                    isDark ? 0.24 : 0.20,
                                  ),
                              };

                              return LiquidGlassCard(
                                variant: LiquidGlassVariant.embossedCard,
                                borderRadius: BorderRadius.circular(16),
                                cornerAccentColor: statusAccent,
                                cornerAccentAlpha: statusPeakAlpha,
                                cornerAccentRadius: 1.9,
                                borderColor: isSos ? sosBorderColor : null,
                                rimWidth: isSos ? 1.8 : 1.15,
                                child: InkWell(
                                  onTap: () => widget.onTapMember(m),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                      CircleAvatar(
                                        radius: 21,
                                        backgroundColor: avatarColor,
                                        child: Text(
                                          m.initials,
                                          style: TextStyle(
                                            color: avatarForegroundColor,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    m.displayName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                MemberStatusBadge(
                                                  status: m.displayStatus,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              m.locationLabel ??
                                                  m.geohazard?.areaLabel ??
                                                  'Lokasi terakhir belum tersedia',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: muted,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    GeoUtils.formatRelativeTime(
                                                      m.recordedAt,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: muted,
                                                    ),
                                                  ),
                                                ),
                                                if (m.batteryPct != null) ...[
                                                  Text(
                                                    ' · ',
                                                    style: TextStyle(
                                                      color: muted,
                                                    ),
                                                  ),
                                                  Icon(
                                                    Icons.battery_std_rounded,
                                                    size: 13,
                                                    color: m.batteryPct! <= 25
                                                        ? CuakColors.sosFor(
                                                            context,
                                                          )
                                                        : muted,
                                                  ),
                                                  Text(
                                                    '${m.batteryPct}%',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: muted,
                                                    ),
                                                  ),
                                                ],
                                                if (m.geohazard != null &&
                                                    m.geohazard!
                                                        .isInHazardZone) ...[
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      m.geohazard!.humanSummary,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            CuakColors.siagaFor(
                                                          context,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SheetMapIconButton extends StatelessWidget {
  const _SheetMapIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      variant: LiquidGlassVariant.button,
      borderRadius: BorderRadius.circular(22),
      showTopHighlight: false,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: onTap,
          icon: Icon(icon, color: CuakColors.primaryInkFor(context)),
        ),
      ),
    );
  }
}

class _FloatingAmanSosMetaball extends StatelessWidget {
  const _FloatingAmanSosMetaball({
    required this.onSafeCheckIn,
    required this.onTriggerSos,
  });

  final VoidCallback onSafeCheckIn;
  final VoidCallback onTriggerSos;

  static const double _width = 188.0;
  static const double _height = 98.0;

  static Path _buildHullPath() {
    const yc = _height / 2;
    const x1 = 42.0;
    const r1 = 42.0;
    const x2 = 139.0;
    const r2 = 49.0;

    final p1Bot = Offset(x1 + r1 * 0.5, yc + r1 * 0.8660254);
    final p1Top = Offset(x1 + r1 * 0.5, yc - r1 * 0.8660254);
    final p2Top = Offset(x2 - r2 * 0.5, yc - r2 * 0.8660254);
    final p2Bot = Offset(x2 - r2 * 0.5, yc + r2 * 0.8660254);

    return Path()
      ..moveTo(p1Bot.dx, p1Bot.dy)
      ..arcTo(
        Rect.fromCircle(center: const Offset(x1, yc), radius: r1),
        math.pi / 3,
        4 * math.pi / 3,
        false,
      )
      ..cubicTo(
        p1Top.dx + 14.5,
        p1Top.dy + 8.37,
        p2Top.dx - 14.5,
        p2Top.dy + 8.37,
        p2Top.dx,
        p2Top.dy,
      )
      ..arcTo(
        Rect.fromCircle(center: const Offset(x2, yc), radius: r2),
        -2 * math.pi / 3,
        4 * math.pi / 3,
        false,
      )
      ..cubicTo(
        p2Bot.dx - 14.5,
        p2Bot.dy - 8.37,
        p1Bot.dx + 14.5,
        p1Bot.dy - 8.37,
        p1Bot.dx,
        p1Bot.dy,
      )
      ..close();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);
    final hullPath = _buildHullPath();

    return SizedBox(
      width: _width,
      height: _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _MetaballShellPainter(
                  path: hullPath,
                  isDark: isDark,
                ),
              ),
            ),
          ),
          ClipPath(
            clipper: _MetaballClipper(hullPath),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
              child: SizedBox(
                width: _width,
                height: _height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0x4D182032), Color(0x2E101624)]
                          : const [Color(0x3DFFFFFF), Color(0x1FF1F5FE)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 5,
            top: 12,
            width: 74,
            height: 74,
            child: _LiquidGlassSafeCircleButton(
              isDark: isDark,
              onPressed: onSafeCheckIn,
            ),
          ),
          Positioned(
            left: 95,
            top: 5,
            width: 88,
            height: 88,
            child: _HoldToTriggerSosButton(onTriggerSos: onTriggerSos),
          ),
        ],
      ),
    );
  }
}

class _LiquidGlassSafeCircleButton extends StatelessWidget {
  const _LiquidGlassSafeCircleButton({
    required this.isDark,
    required this.onPressed,
  });

  final bool isDark;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'SAYA AMAN',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(
                alpha: isDark ? 0.34 : 0.28,
              ),
              blurRadius: 12,
              spreadRadius: -2,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: SizedBox(
              width: 74,
              height: 74,
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onPressed,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFF4ADE80).withValues(
                                alpha: isDark ? 0.86 : 0.92,
                              ),
                              const Color(0xFF10B981).withValues(
                                alpha: isDark ? 0.78 : 0.88,
                              ),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: isDark ? 0.40 : 0.82,
                            ),
                            width: 1.1,
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.48, 1.0],
                              colors: [
                                Colors.white.withValues(alpha: 0.38),
                                Colors.white.withValues(alpha: 0.05),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.verified_user_rounded,
                              size: 22,
                              color: Colors.white,
                            ),
                            SizedBox(height: 3),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'SAYA AMAN',
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 8.0,
                                    letterSpacing: 0.2,
                                    height: 1.05,
                                  ),
                                ),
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
      ),
    );
  }
}

class _MetaballClipper extends CustomClipper<Path> {
  const _MetaballClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(covariant _MetaballClipper oldClipper) => false;
}

class _MetaballShellPainter extends CustomPainter {
  const _MetaballShellPainter({
    required this.path,
    required this.isDark,
  });

  final Path path;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final outerShadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = isDark
          ? Colors.black.withValues(alpha: 0.40)
          : CuakColors.navy.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 8);
    canvas.drawPath(path, outerShadowPaint);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.42),
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.24),
              ]
            : [
                Colors.white.withValues(alpha: 0.94),
                Colors.white.withValues(alpha: 0.36),
                Colors.white.withValues(alpha: 0.80),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _MetaballShellPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _HoldToTriggerSosButton extends StatefulWidget {
  const _HoldToTriggerSosButton({required this.onTriggerSos});

  final VoidCallback onTriggerSos;

  @override
  State<_HoldToTriggerSosButton> createState() =>
      _HoldToTriggerSosButtonState();
}

class _HoldToTriggerSosButtonState extends State<_HoldToTriggerSosButton>
    with SingleTickerProviderStateMixin {
  static const Duration _holdDuration = Duration(seconds: 2);
  static const double _moveCancelSlop = 18.0;

  late final AnimationController _controller;
  bool _holding = false;
  bool _completed = false;
  int? _activePointer;
  Offset? _downPosition;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _holdDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && _holding) {
          _completed = true;
          setState(() => _holding = false);
          _activePointer = null;
          _downPosition = null;
          _controller.reset();
          HapticFeedback.heavyImpact();
          widget.onTriggerSos();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startHold(PointerDownEvent event) {
    if (_holding) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
    _completed = false;
    setState(() => _holding = true);
    HapticFeedback.selectionClick();
    _controller.forward(from: 0);
  }

  void _cancelHold({required bool showHint}) {
    if (!_holding) return;
    final shouldShowHint = showHint && !_completed;
    _activePointer = null;
    _downPosition = null;
    _controller.stop();
    _controller.reset();
    setState(() => _holding = false);
    if (shouldShowHint && mounted) {
      showAppToast(
        context,
        message: 'Tahan tombol SOS selama 2 detik untuk mengirim darurat.',
        icon: Icons.touch_app_rounded,
        accentColor: CuakColors.sos,
        duration: const Duration(seconds: 2),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CuakColors.isDark(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Tombol Darurat SOS',
      hint: 'Tahan selama 2 detik untuk memicu sinyal darurat SOS',
      onLongPress: widget.onTriggerSos,
      child: AnimatedScale(
        scale: _holding ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF3B30).withValues(
                  alpha: isDark ? 0.44 : 0.36,
                ),
                blurRadius: 14,
                spreadRadius: -2,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: SizedBox(
                width: 88,
                height: 88,
                child: Material(
                  type: MaterialType.transparency,
                  shape: const CircleBorder(),
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _startHold,
                    onPointerMove: (event) {
                      if (!_holding || event.pointer != _activePointer) return;
                      final down = _downPosition;
                      if (down != null &&
                          (event.position - down).distance > _moveCancelSlop) {
                        _cancelHold(showHint: false);
                      }
                    },
                    onPointerUp: (event) {
                      if (event.pointer == _activePointer) {
                        _cancelHold(showHint: true);
                      }
                    },
                    onPointerCancel: (event) {
                      if (event.pointer == _activePointer) {
                        _cancelHold(showHint: false);
                      }
                    },
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        final progress = _holding ? _controller.value : 0.0;
                        final remainingSec =
                            ((1.0 - progress) * 2.0).clamp(0.1, 2.0);
                        return Stack(
                          fit: StackFit.expand,
                          alignment: Alignment.center,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDark
                                      ? const [
                                          Color(0xE8FF453A),
                                          Color(0xE0C81E1E),
                                        ]
                                      : const [
                                          Color(0xEBFF4B3E),
                                          Color(0xE8E11D1D),
                                        ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(
                                    alpha: isDark ? 0.40 : 0.72,
                                  ),
                                  width: 1.1,
                                ),
                              ),
                            ),
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: const [0.0, 0.48, 1.0],
                                    colors: [
                                      Colors.white.withValues(alpha: 0.36),
                                      Colors.white.withValues(alpha: 0.05),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (_holding)
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: CircularProgressIndicator(
                                  value: progress,
                                  strokeWidth: 3.5,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.25),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'SOS',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 22,
                                      letterSpacing: 1.0,
                                      height: 1.05,
                                    ),
                                  ),
                                  if (_holding)
                                    Text(
                                      '${remainingSec.toStringAsFixed(1)}s',
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
