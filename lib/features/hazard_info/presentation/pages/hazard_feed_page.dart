import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../family_map/presentation/providers/family_workspace_controller.dart';
import '../../domain/entities/hazard_entities.dart';
import '../providers/hazard_provider.dart';

/// Tab 2 (Bencana) — Informasi Kebencanaan Resmi MAGMA Indonesia terpersonalisasi (PRD F-04 & F-07).
class HazardFeedPage extends ConsumerStatefulWidget {
  const HazardFeedPage({super.key});

  @override
  ConsumerState<HazardFeedPage> createState() => _HazardFeedPageState();
}

class _HazardFeedPageState extends ConsumerState<HazardFeedPage> {
  bool _onlyRelevant = true;

  @override
  Widget build(BuildContext context) {
    final hazardsAsync = ref.watch(hazardControllerProvider);
    final workspace = ref.watch(familyWorkspaceControllerProvider);
    final membersWithCoords =
        workspace.members.where((m) => m.hasCoordinates).toList();
    final muted = CuakColors.mutedFor(context);

    double? minDistanceToFamily(double lat, double lng) {
      if (membersWithCoords.isEmpty) return null;
      double best = double.infinity;
      for (final m in membersWithCoords) {
        final d = GeoUtils.haversineKm(
          lat1: m.lat!,
          lng1: m.lng!,
          lat2: lat,
          lng2: lng,
        );
        if (d < best) best = d;
      }
      return best.isFinite ? best : null;
    }

    String? nearestMemberName(double lat, double lng) {
      if (membersWithCoords.isEmpty) return null;
      var bestMember = membersWithCoords.first;
      double best = double.infinity;
      for (final m in membersWithCoords) {
        final d = GeoUtils.haversineKm(
          lat1: m.lat!,
          lng1: m.lng!,
          lat2: lat,
          lng2: lng,
        );
        if (d < best) {
          best = d;
          bestMember = m;
        }
      }
      return '${bestMember.displayName.split(" ").first} (${GeoUtils.formatDistanceKm(best)})';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Info Bencana MAGMA',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang data MAGMA',
            onPressed: () =>
                ref.read(hazardControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: hazardsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, size: 42, color: muted),
                const SizedBox(height: 10),
                const Text('Gagal memuat data MAGMA Indonesia.'),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () =>
                      ref.read(hazardControllerProvider.notifier).refresh(),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (snapshot) {
          final volcanoes = _onlyRelevant
              ? snapshot.volcanoes.where((v) {
                  final d = minDistanceToFamily(v.lat, v.lng);
                  return d == null || d <= 150;
                }).toList()
              : snapshot.volcanoes;

          final earthquakes = _onlyRelevant
              ? snapshot.earthquakes.where((eq) {
                  final d = minDistanceToFamily(eq.lat, eq.lng);
                  return d == null || d <= 200;
                }).toList()
              : snapshot.earthquakes;

          final groundMovements = snapshot.groundMovements;

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(hazardControllerProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.family_restroom_rounded, size: 17),
                      label: Text(
                        'Relevan Keluarga',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.public_rounded, size: 17),
                      label: Text(
                        'Semua Nasional',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: {_onlyRelevant},
                  onSelectionChanged: (s) =>
                      setState(() => _onlyRelevant = s.first),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.verified_outlined, size: 14, color: muted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Sumber: MAGMA Indonesia, PVMBG – Kementerian ESDM · ${snapshot.sourceMode.label}${snapshot.isStale ? " (Basi/Stale)" : ""} (${GeoUtils.formatRelativeTime(snapshot.fetchedAt)})',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ================= GUNUNG API =================
                _SectionHeading(
                  icon: Icons.volcano_rounded,
                  color: CuakColors.siagaFor(context),
                  title: 'Gunung Api Aktif (VAR / VEN / VONA)',
                ),
                const SizedBox(height: 8),
                if (volcanoes.isEmpty)
                  const _EmptyHint(
                    'Tidak ada gunung api aktif dalam radius 150 km dari lokasi keluarga.',
                  )
                else
                  ...volcanoes.map(
                    (v) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _VolcanoCard(
                        volcano: v,
                        nearestFamilyLabel: nearestMemberName(v.lat, v.lng),
                        lowSignalMode: workspace.lowSignalMode,
                      ),
                    ),
                  ),

                const SizedBox(height: 12),
                // ================= GEMPA BUMI & TSUNAMI =================
                _SectionHeading(
                  icon: Icons.waves_rounded,
                  color: CuakColors.warnFor(context),
                  title: 'Kajian Gempa Bumi & Potensi Tsunami',
                ),
                const SizedBox(height: 8),
                if (earthquakes.isEmpty)
                  const _EmptyHint(
                    'Tidak ada gempa bumi terbaru dalam radius relevan keluarga.',
                  )
                else
                  ...earthquakes.map(
                    (eq) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _EarthquakeCard(
                        earthquake: eq,
                        nearestFamilyLabel: nearestMemberName(eq.lat, eq.lng),
                      ),
                    ),
                  ),

                const SizedBox(height: 12),
                // ================= GERAKAN TANAH =================
                _SectionHeading(
                  icon: Icons.terrain_rounded,
                  color: CuakColors.primaryInkFor(context),
                  title: 'Tanggapan Gerakan Tanah (Longsor)',
                ),
                const SizedBox(height: 8),
                ...groundMovements.map(
                  (gm) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _GroundMovementCard(
                      item: gm,
                      nearestFamilyLabel: gm.hasCoordinates
                          ? nearestMemberName(gm.lat!, gm.lng!)
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.color,
    required this.title,
  });

  final IconData icon;
  final Color color;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          text,
          style: TextStyle(fontSize: 12.5, color: CuakColors.mutedFor(context)),
        ),
      ),
    );
  }
}

class _VolcanoCard extends StatelessWidget {
  const _VolcanoCard({
    required this.volcano,
    required this.nearestFamilyLabel,
    required this.lowSignalMode,
  });

  final VolcanoInfo volcano;
  final String? nearestFamilyLabel;
  final bool lowSignalMode;

  @override
  Widget build(BuildContext context) {
    final badgeColor = volcano.statusLevel >= 4
        ? CuakColors.sosFor(context)
        : volcano.statusLevel == 3
            ? CuakColors.siagaFor(context)
            : CuakColors.warnFor(context);
    final muted = CuakColors.mutedFor(context);
    final primaryInk = CuakColors.primaryInkFor(context);
    final primarySoft = CuakColors.primarySoftFor(context);
    final warnColor = CuakColors.warnFor(context);
    final warnSoft = CuakColors.warnSoftFor(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    volcano.statusLabel,
                    style: TextStyle(
                      color: badgeColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
                if (volcano.vonaColorCode != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: CuakColors.offlineSoftFor(context),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'VONA: ${volcano.vonaColorCode}',
                      style: AppTheme.monoStyle(
                        fontSize: 10.5,
                        color: CuakColors.inkFor(context),
                      ),
                    ),
                  ),
                if (volcano.elevationM > 0)
                  Text(
                    '${volcano.elevationM} mdpl',
                    style: AppTheme.monoStyle(fontSize: 11, color: muted),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              volcano.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              '${volcano.kabupaten} · ${volcano.province}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            if (nearestFamilyLabel != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_pin_circle_rounded,
                      size: 15,
                      color: primaryInk,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'Anggota terdekat: $nearestFamilyLabel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primaryInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(volcano.varSummary, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: warnSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: warnColor.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rekomendasi Resmi PVMBG:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: warnColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    volcano.recommendation,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  volcano.updatedAtLabel,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                Text(
                  lowSignalMode
                      ? '• CCTV nonaktif (Hemat Sinyal)'
                      : '• Visual CCTV: ${volcano.visualImageUrl != null ? "Tersedia" : "Menunggu Proxy"}',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EarthquakeCard extends StatelessWidget {
  const _EarthquakeCard({
    required this.earthquake,
    required this.nearestFamilyLabel,
  });

  final EarthquakeInfo earthquake;
  final String? nearestFamilyLabel;

  @override
  Widget build(BuildContext context) {
    final tsunamiColor = earthquake.tsunamiPotential
        ? CuakColors.sosFor(context)
        : CuakColors.safeFor(context);
    final tsunamiBg = earthquake.tsunamiPotential
        ? CuakColors.sosSoftFor(context)
        : CuakColors.safeSoftFor(context);
    final muted = CuakColors.mutedFor(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tsunamiBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: tsunamiColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        earthquake.tsunamiPotential
                            ? Icons.warning_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 14,
                        color: tsunamiColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          earthquake.tsunamiPotential
                              ? 'BERPOTENSI TSUNAMI'
                              : 'Tidak Berpotensi Tsunami',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tsunamiColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  earthquake.datetimeWib,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              earthquake.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Magnitudo ${earthquake.magnitude.toStringAsFixed(1).replaceAll(".", ",")} · Kedalaman ${earthquake.depthKm.round()} km · ${earthquake.intensityMmi}',
              style: AppTheme.monoStyle(fontSize: 11.5, color: muted),
            ),
            if (nearestFamilyLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                'Jarak ke anggota terdekat: $nearestFamilyLabel',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CuakColors.primaryInkFor(context),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              earthquake.recommendation,
              style: const TextStyle(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroundMovementCard extends StatelessWidget {
  const _GroundMovementCard({
    required this.item,
    required this.nearestFamilyLabel,
  });

  final GroundMovementInfo item;
  final String? nearestFamilyLabel;

  @override
  Widget build(BuildContext context) {
    final muted = CuakColors.mutedFor(context);
    final warnColor = CuakColors.warnFor(context);
    final warnSoft = CuakColors.warnSoftFor(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: warnSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Kerentanan ${item.vulnerability}',
                    style: TextStyle(
                      color: warnColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  item.datetimeLabel,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              'Kec. ${item.district}, ${item.city}, ${item.province}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            if (nearestFamilyLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                'Anggota terdekat: $nearestFamilyLabel',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CuakColors.primaryInkFor(context),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(item.description, style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 6),
            Text(
              'Rekomendasi: ${item.recommendation}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: CuakColors.inkFor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
