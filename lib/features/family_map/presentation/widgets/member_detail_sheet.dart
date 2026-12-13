import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';
import '../../../hazard_info/presentation/providers/hazard_provider.dart';
import '../../domain/entities/family_entities.dart';
import '../providers/family_workspace_controller.dart';
import 'status_badge.dart';

class MemberDetailSheet extends ConsumerStatefulWidget {
  const MemberDetailSheet({super.key, required this.memberId});
  final String memberId;

  @override
  ConsumerState<MemberDetailSheet> createState() => _MemberDetailSheetState();
}

class _MemberDetailSheetState extends ConsumerState<MemberDetailSheet> {
  bool _checkingMagma = false;

  Future<void> _recheckMagma() async {
    setState(() => _checkingMagma = true);
    final res = await ref
        .read(familyWorkspaceControllerProvider.notifier)
        .refreshMemberGeohazard(widget.memberId, forceRefresh: true);
    if (!mounted) return;
    setState(() => _checkingMagma = false);
    showAppToast(
      context,
      message: res != null
          ? 'Analisis MAGMA diperbarui: ${res.humanSummary}'
          : 'Belum dapat menghubungi API MAGMA. Menampilkan data terakhir.',
      icon: res != null ? Icons.analytics_rounded : Icons.cloud_off_rounded,
      accentColor: res != null ? CuakColors.primaryStrong : CuakColors.warn,
    );
  }

  Future<void> _launchMaps(double lat, double lng) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _launchDial(String phone) async {
    final uri = Uri.parse('tel:$phone');
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(familyWorkspaceControllerProvider);
    final hazards = ref.watch(hazardControllerProvider).valueOrNull;
    final matches = workspace.members.where((m) => m.userId == widget.memberId);
    final FamilyMember? member = matches.isNotEmpty ? matches.first : null;

    if (member == null) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(24),
        child: SafeArea(
          child: Text(
            'Data anggota belum tersedia.',
            style: TextStyle(color: CuakColors.mutedFor(context)),
          ),
        ),
      );
    }

    // Hitung jarak Haversine ke gunung api aktif & gempa terdekat (PRD FR-03.4).
    String? nearestVolcanoText;
    String? nearestQuakeText;
    if (member.hasCoordinates && hazards != null) {
      if (hazards.volcanoes.isNotEmpty) {
        var best = hazards.volcanoes.first;
        var bestDist = GeoUtils.haversineKm(
          lat1: member.lat!,
          lng1: member.lng!,
          lat2: best.lat,
          lng2: best.lng,
        );
        for (final v in hazards.volcanoes.skip(1)) {
          final d = GeoUtils.haversineKm(
            lat1: member.lat!,
            lng1: member.lng!,
            lat2: v.lat,
            lng2: v.lng,
          );
          if (d < bestDist) {
            best = v;
            bestDist = d;
          }
        }
        nearestVolcanoText =
            '${GeoUtils.formatDistanceKm(bestDist)} dari ${best.name} (${best.statusLabel})';
      }
      if (hazards.earthquakes.isNotEmpty) {
        final eq = hazards.earthquakes.first;
        final d = GeoUtils.haversineKm(
          lat1: member.lat!,
          lng1: member.lng!,
          lat2: eq.lat,
          lng2: eq.lng,
        );
        nearestQuakeText =
            '${GeoUtils.formatDistanceKm(d)} dari episenter M ${eq.magnitude.toStringAsFixed(1).replaceAll('.', ',')}';
      }
    }

    final geo = member.geohazard;
    final isCoordinator = workspace.activeGroup?.isCoordinator ?? false;
    final muted = CuakColors.mutedFor(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return LiquidGlassBox(
          variant: LiquidGlassVariant.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Material(
            type: MaterialType.transparency,
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CuakColors.borderFor(context),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: MemberStatusBadge.avatarBackgroundFor(
                      member.displayStatus,
                    ),
                    child: Text(
                      member.initials,
                      style: TextStyle(
                        color: MemberStatusBadge.avatarForegroundFor(
                          member.displayStatus,
                        ),
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.displayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        MemberStatusBadge(status: member.displayStatus),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Telemetri cepat (Update terakhir, Baterai, Mode Privasi)
              Row(
                children: [
                  _TelemetryBox(
                    label: 'Diperbarui',
                    value: GeoUtils.formatRelativeTime(member.recordedAt),
                  ),
                  const SizedBox(width: 8),
                  _TelemetryBox(
                    label: 'Baterai',
                    value: member.batteryPct != null
                        ? '${member.batteryPct}%'
                        : '-',
                  ),
                  const SizedBox(width: 8),
                  _TelemetryBox(
                    label: 'Mode Lokasi',
                    value: member.sharingMode == LocationSharingMode.always
                        ? 'Berkala'
                        : 'Darurat',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (member.sosActive && isCoordinator) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: CuakColors.safe,
                    foregroundColor: CuakColors.safeOnColor,
                  ),
                  onPressed: () async {
                    final msg = await ref
                        .read(familyWorkspaceControllerProvider.notifier)
                        .resolveSosForMember(member.userId);
                    if (context.mounted) {
                      Navigator.pop(context);
                      showAppToast(
                        context,
                        message: msg,
                        icon: Icons.verified_user_rounded,
                        accentColor: CuakColors.safeInk,
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Tandai SOS Selesai (Koordinator)'),
                ),
                const SizedBox(height: 12),
              ],
              // Alamat & Pesan Check-In terakhir
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.locationLabel ??
                            geo?.areaLabel ??
                            'Lokasi belum tersedia',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (member.latestMessage != null &&
                          member.latestMessage!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '"${member.latestMessage}"',
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                      if (member.hasCoordinates) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${member.lat!.toStringAsFixed(5)}, ${member.lng!.toStringAsFixed(5)}',
                          style: AppTheme.monoStyle(
                            fontSize: 11.5,
                            color: muted,
                          ),
                        ),
                      ],
                      if (nearestVolcanoText != null) ...[
                        const Divider(height: 18),
                        Row(
                          children: [
                            Icon(
                              Icons.volcano_rounded,
                              size: 16,
                              color: CuakColors.siagaFor(context),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                nearestVolcanoText,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (nearestQuakeText != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.waves_rounded,
                              size: 16,
                              color: CuakColors.warnFor(context),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                nearestQuakeText,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Analisis 5 Kawasan Bahaya MAGMA',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _checkingMagma ? null : _recheckMagma,
                    icon: _checkingMagma
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Cek Live'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (geo == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Belum dapat diperiksa — tekan "Cek Live" untuk memanggil endpoint resmi MAGMA /public/geohazard/my-location.',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ),
                )
              else
                GeohazardZonesGrid(assessment: geo),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (member.hasCoordinates)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _launchMaps(member.lat!, member.lng!),
                        icon: const Icon(Icons.directions_rounded),
                        label: const Text(
                          'Arahkan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  if (member.hasCoordinates && member.phone != null)
                    const SizedBox(width: 10),
                  if (member.phone != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchDial(member.phone!),
                        icon: const Icon(Icons.call_rounded),
                        label: const Text(
                          'Telepon',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}

class GeohazardZonesGrid extends StatelessWidget {
  const GeohazardZonesGrid({super.key, required this.assessment});
  final GeohazardAssessment assessment;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ZoneRow(
          title: '1. KRB Gunung Api',
          status: assessment.hasVolcanoHazard
              ? 'KRB ${assessment.volcanoKrbLevel ?? ""} ${assessment.volcanoKrbName}'
              : 'Di luar KRB',
          detail: assessment.volcanoKrbRemark ??
              'Tidak termasuk dalam poligon KRB gunung api aktif.',
          isDanger: assessment.hasVolcanoHazard,
          tooltip:
              'KRB = Kawasan Rawan Bencana resmi PVMBG (Level I–III, makin tinggi makin berbahaya).',
        ),
        const SizedBox(height: 8),
        _ZoneRow(
          title: '2. Advisory Gunung Api (Lahar)',
          status: assessment.hasVolcanoAdvisory
              ? assessment.volcanoAdvisoryName!
              : 'Tidak ada advisory',
          detail: assessment.volcanoAdvisoryRemark ??
              'Tidak berada pada jalur pemodelan lahar/rombakan.',
          isWarn: assessment.hasVolcanoAdvisory,
        ),
        const SizedBox(height: 8),
        _ZoneRow(
          title: '3. Zona Gerakan Tanah (Longsor)',
          status:
              assessment.groundMovementLevel ?? 'Tidak termasuk kawasan ini',
          detail: assessment.groundMovementRemark ??
              'Sumber: Peta Zona Kerentanan Gerakan Tanah PVMBG.',
          isDanger: (assessment.groundMovementLevel ?? '')
              .toLowerCase()
              .contains('tinggi'),
          isWarn: (assessment.groundMovementLevel ?? '')
              .toLowerCase()
              .contains('menengah'),
        ),
        const SizedBox(height: 8),
        _ZoneRow(
          title: '4. KRB Gempa Bumi (MMI)',
          status: assessment.earthquakeClass ?? 'Tidak tersedia',
          detail: assessment.earthquakeMmi ??
              'MMI (Modified Mercalli Intensity) mengukur tingkat guncangan gempa di permukaan.',
          isWarn: assessment.hasHighEarthquakeHazard,
        ),
        const SizedBox(height: 8),
        _ZoneRow(
          title: '5. KRB Tsunami',
          status: assessment.hasTsunamiHazard
              ? 'Rawan (${assessment.tsunamiLevel})'
              : 'Tidak terdampak',
          detail: assessment.tsunamiArea ??
              'Lokasi berada di luar kawasan rawan tsunami pesisir.',
          isDanger: assessment.hasTsunamiHazard,
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Sumber: MAGMA Indonesia (PVMBG) · ${assessment.isFromCache ? "Cache lokal" : "Live"} (${GeoUtils.formatRelativeTime(assessment.checkedAt)})',
            style: TextStyle(
              fontSize: 11,
              color: CuakColors.mutedFor(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow({
    required this.title,
    required this.status,
    required this.detail,
    this.isDanger = false,
    this.isWarn = false,
    this.tooltip,
  });

  final String title;
  final String status;
  final String detail;
  final bool isDanger;
  final bool isWarn;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final accent = isDanger
        ? CuakColors.sosFor(context)
        : isWarn
            ? CuakColors.warnFor(context)
            : CuakColors.safeFor(context);
    final bg = isDanger
        ? CuakColors.sosSoftFor(context)
        : isWarn
            ? CuakColors.warnSoftFor(context)
            : Theme.of(context).colorScheme.surface;
    final muted = CuakColors.mutedFor(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (isDanger || isWarn)
              ? accent.withValues(alpha: 0.35)
              : CuakColors.borderFor(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(fontSize: 12, color: muted),
          ),
          if (tooltip != null) ...[
            const SizedBox(height: 4),
            Text(
              tooltip!,
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TelemetryBox extends StatelessWidget {
  const _TelemetryBox({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: CuakColors.canvasFor(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: CuakColors.borderFor(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: CuakColors.mutedFor(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
