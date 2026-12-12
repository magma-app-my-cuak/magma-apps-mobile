import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/family_entities.dart';
import 'status_badge.dart';

class FamilyActionSheet extends StatelessWidget {
  const FamilyActionSheet({
    super.key,
    required this.sortedMembers,
    required this.respondedSafeCount,
    required this.isCoordinator,
    required this.onSafeCheckIn,
    required this.onTriggerSos,
    required this.onSendPing,
    required this.onTapMember,
  });

  final List<FamilyMember> sortedMembers;
  final int respondedSafeCount;
  final bool isCoordinator;
  final VoidCallback onSafeCheckIn;
  final VoidCallback onTriggerSos;
  final VoidCallback onSendPing;
  final ValueChanged<FamilyMember> onTapMember;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final border = CuakColors.borderFor(context);
    final muted = CuakColors.mutedFor(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.36,
      minChildSize: 0.24,
      maxChildSize: 0.78,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 18,
                offset: Offset(0, -4),
              ),
            ],
          ),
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
                          color: border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // TOMBOL DARURAT UTAMA >= 64dp (PRD FR-05.1 & FR-05.2)
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 64),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: CuakColors.safe,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: onSafeCheckIn,
                                icon: const Icon(
                                  Icons.verified_user_rounded,
                                  size: 22,
                                ),
                                label: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SAYA AMAN',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      '1 ketuk kabari',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10.5),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: _HoldToTriggerSosButton(
                              onTriggerSos: onTriggerSos,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Anggota Keluarga (${sortedMembers.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '$respondedSafeCount dari ${sortedMembers.length} konfirmasi aman · Ketuk peta utk cek KRB',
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
                          if (isCoordinator)
                            TextButton.icon(
                              onPressed: onSendPing,
                              icon: Icon(
                                Icons.campaign_rounded,
                                size: 18,
                                color: CuakColors.primaryInkFor(context),
                              ),
                              label: Text(
                                'Ping',
                                style: TextStyle(
                                  color: CuakColors.primaryInkFor(context),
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                sliver: SliverList.separated(
                  itemCount: sortedMembers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final m = sortedMembers[index];
                    final avatarColor = MemberStatusBadge.foregroundFor(
                      m.displayStatus,
                    );
                    final isSos = m.displayStatus == MemberDisplayStatus.sos;
                    final sosBorderColor = brightness == Brightness.dark
                        ? CuakColors.darkSos
                        : CuakColors.sos;

                    return InkWell(
                      onTap: () => onTapMember(m),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSos ? sosBorderColor : border,
                            width: isSos ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 21,
                              backgroundColor: avatarColor,
                              child: Text(
                                m.initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          m.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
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
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: muted,
                                          ),
                                        ),
                                      ),
                                      if (m.batteryPct != null) ...[
                                        Text(
                                          ' · ',
                                          style: TextStyle(color: muted),
                                        ),
                                        Icon(
                                          Icons.battery_std_rounded,
                                          size: 13,
                                          color: m.batteryPct! <= 25
                                              ? CuakColors.sosFor(context)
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
                                          m.geohazard!.isInHazardZone) ...[
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            m.geohazard!.humanSummary,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: CuakColors.siagaFor(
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
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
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
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) {
        messenger.clearSnackBars();
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Tahan tombol SOS selama 2 detik untuk mengirim darurat.',
            ),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Tombol Darurat SOS',
      hint: 'Tahan selama 2 detik untuk memicu sinyal darurat SOS',
      onLongPress: widget.onTriggerSos,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Material(
            color: CuakColors.sos,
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
                    alignment: Alignment.center,
                    children: [
                      if (_holding)
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress,
                              heightFactor: 1.0,
                              child: ColoredBox(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.sos_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'SOS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    _holding
                                        ? '${remainingSec.toStringAsFixed(1)} dtk'
                                        : 'Tahan 2 dtk',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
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
    );
  }
}
