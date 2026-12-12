import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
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
    required this.onOpenLayers,
    required this.onUpdateGps,
    this.statusBannerMessage,
  });

  final List<FamilyGroup> groups;
  final String activeGroupId;
  final bool isOnline;
  final int pendingCount;
  final DateTime lastUpdatedAt;
  final String? statusBannerMessage;
  final ValueChanged<String> onSelectGroup;
  final VoidCallback onOpenLayers;
  final VoidCallback onUpdateGps;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // Circle Switcher Dropdown Pill (>=44px height)
                Expanded(
                  child: Material(
                    color: surface.withValues(alpha: 0.96),
                    elevation: 2,
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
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
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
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
                const SizedBox(width: 8),
                _MapCircleIconButton(
                  icon: Icons.layers_rounded,
                  tooltip: 'Layer Peta MAGMA',
                  onTap: onOpenLayers,
                ),
                const SizedBox(width: 6),
                _MapCircleIconButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Perbarui GPS Saya',
                  onTap: onUpdateGps,
                ),
              ],
            ),
            if (!isOnline || pendingCount > 0 || statusBannerMessage != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: CuakColors.obsidian.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(8),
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
          ],
        ),
      ),
    );
  }
}

class _MapCircleIconButton extends StatelessWidget {
  const _MapCircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
      elevation: 2,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: onTap,
        icon: Icon(icon, color: CuakColors.navyInkFor(context)),
      ),
    );
  }
}
