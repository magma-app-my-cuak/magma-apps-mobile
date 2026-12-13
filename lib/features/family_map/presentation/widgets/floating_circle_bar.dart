import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/family_entities.dart';

class FloatingCircleBar extends StatelessWidget {
  const FloatingCircleBar({
    super.key,
    required this.groups,
    required this.activeGroupId,
    required this.isOnline,
    required this.pendingCount,
    required this.lastUpdatedAt,
    required this.onSelectGroup,
    this.statusBannerMessage,
  });

  final List<FamilyGroup> groups;
  final String activeGroupId;
  final bool isOnline;
  final int pendingCount;
  final DateTime lastUpdatedAt;
  final String? statusBannerMessage;
  final ValueChanged<String> onSelectGroup;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // Circle Switcher Dropdown Pill (>=44px height) dengan efek Liquid Glass
                Expanded(
                  child: LiquidGlassBox(
                    variant: LiquidGlassVariant.pill,
                    borderRadius: BorderRadius.circular(22),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: groups.isEmpty
                                  ? null
                                  : (groups.any((g) => g.id == activeGroupId)
                                      ? activeGroupId
                                      : groups.first.id),
                              isExpanded: true,
                              isDense: true,
                              borderRadius: BorderRadius.circular(18),
                              dropdownColor: CuakColors.isDark(context)
                                  ? const Color(0xF5171E2E)
                                  : const Color(0xFAFFFFFF),
                              elevation: 6,
                              hint: Row(
                                children: [
                                  Icon(
                                    Icons.groups_rounded,
                                    size: 18,
                                    color: CuakColors.primaryInkFor(context),
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Belum ada grup keluarga',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                              items: groups
                                  .map(
                                    (g) => DropdownMenuItem(
                                      value: g.id,
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.groups_rounded,
                                            size: 18,
                                            color: CuakColors.primaryInkFor(
                                              context,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              g.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (id) {
                                if (id != null) onSelectGroup(id);
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (!isOnline || pendingCount > 0 || statusBannerMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LiquidGlassBox(
                  dark: true,
                  borderRadius: BorderRadius.circular(14),
                  blurSigma: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isOnline
                            ? Icons.cloud_upload_rounded
                            : Icons.wifi_off_rounded,
                        color: CuakColors.darkWarn,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          !isOnline
                              ? 'Mode Sinyal Lemah — menampilkan data terakhir (${GeoUtils.formatRelativeTime(lastUpdatedAt)}).'
                              : pendingCount > 0
                                  ? '$pendingCount laporan menunggu sinyal untuk dikirim otomatis.'
                                  : statusBannerMessage!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
