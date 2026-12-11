import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/geo_utils.dart';

/// Badge status aksesibel: selalu memadukan warna + ikon + label teks (PRD FR-02.4).
class MemberStatusBadge extends StatelessWidget {
  const MemberStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final MemberDisplayStatus status;
  final bool compact;

  static Color foregroundFor(MemberDisplayStatus status) => switch (status) {
        MemberDisplayStatus.sos => CuakColors.sos,
        MemberDisplayStatus.attention => CuakColors.warn,
        MemberDisplayStatus.safe => CuakColors.safe,
        MemberDisplayStatus.offline => CuakColors.offline,
      };

  static Color backgroundFor(MemberDisplayStatus status) => switch (status) {
        MemberDisplayStatus.sos => CuakColors.sosSoft,
        MemberDisplayStatus.attention => CuakColors.warnSoft,
        MemberDisplayStatus.safe => CuakColors.safeSoft,
        MemberDisplayStatus.offline => CuakColors.offlineSoft,
      };

  static IconData iconFor(MemberDisplayStatus status) => switch (status) {
        MemberDisplayStatus.sos => Icons.sos_rounded,
        MemberDisplayStatus.attention => Icons.warning_amber_rounded,
        MemberDisplayStatus.safe => Icons.verified_user_rounded,
        MemberDisplayStatus.offline => Icons.wifi_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final fg = foregroundFor(status);
    final bg = backgroundFor(status);
    return Semantics(
      label: 'Status keselamatan: ${status.label}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: fg.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconFor(status), size: compact ? 13 : 15, color: fg),
            const SizedBox(width: 4),
            Text(
              compact ? status.shortLabel : status.label,
              style: TextStyle(
                color: fg,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
