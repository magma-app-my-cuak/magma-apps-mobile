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

  static Color foregroundFor(
    MemberDisplayStatus status, {
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    return switch (status) {
      MemberDisplayStatus.sos => isDark ? CuakColors.darkSos : CuakColors.sos,
      MemberDisplayStatus.attention =>
        isDark ? CuakColors.darkWarn : CuakColors.warn,
      MemberDisplayStatus.safe =>
        isDark ? CuakColors.darkSafe : CuakColors.safeInk,
      MemberDisplayStatus.offline =>
        isDark ? CuakColors.darkOffline : CuakColors.offline,
    };
  }

  static Color avatarBackgroundFor(MemberDisplayStatus status) =>
      status == MemberDisplayStatus.safe
          ? CuakColors.safe
          : foregroundFor(status);

  static Color avatarForegroundFor(MemberDisplayStatus status) =>
      status == MemberDisplayStatus.safe
          ? CuakColors.safeOnColor
          : Colors.white;

  static Color backgroundFor(
    MemberDisplayStatus status, {
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    return switch (status) {
      MemberDisplayStatus.sos =>
        isDark ? CuakColors.darkSosSoft : CuakColors.sosSoft,
      MemberDisplayStatus.attention =>
        isDark ? CuakColors.darkWarnSoft : CuakColors.warnSoft,
      MemberDisplayStatus.safe =>
        isDark ? CuakColors.darkSafeSoft : CuakColors.safeSoft,
      MemberDisplayStatus.offline =>
        isDark ? CuakColors.darkOfflineSoft : CuakColors.offlineSoft,
    };
  }

  static IconData iconFor(MemberDisplayStatus status) => switch (status) {
        MemberDisplayStatus.sos => Icons.sos_rounded,
        MemberDisplayStatus.attention => Icons.warning_amber_rounded,
        MemberDisplayStatus.safe => Icons.verified_user_rounded,
        MemberDisplayStatus.offline => Icons.wifi_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = foregroundFor(status, brightness: brightness);
    final bg = backgroundFor(status, brightness: brightness);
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
            Flexible(
              child: Text(
                compact ? status.shortLabel : status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
