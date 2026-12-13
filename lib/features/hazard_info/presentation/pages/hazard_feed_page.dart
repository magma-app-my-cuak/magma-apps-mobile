import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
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

enum _HazardFeedSection { volcano, earthquake, groundMovement }

class _HazardFeedItem {
  const _HazardFeedItem({
    required this.section,
    required this.card,
  });

  final _HazardFeedSection section;
  final Widget card;
}

class _HazardFeedPageState extends ConsumerState<HazardFeedPage> {
  static const int _pageSize = 10;

  bool _onlyRelevant = true;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    setState(() => _currentPage = page);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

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

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: LiquidGlassAppBar(
          title: const Text(
            'Info Bencana MAGMA',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang data MAGMA',
              onPressed: () =>
                  ref.read(hazardControllerProvider.notifier).refresh(),
              color: CuakColors.primaryInkFor(context),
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

          final allItems = <_HazardFeedItem>[
            for (final v in volcanoes)
              _HazardFeedItem(
                section: _HazardFeedSection.volcano,
                card: _VolcanoCard(
                  volcano: v,
                  nearestFamilyLabel: nearestMemberName(v.lat, v.lng),
                  lowSignalMode: workspace.lowSignalMode,
                ),
              ),
            for (final eq in earthquakes)
              _HazardFeedItem(
                section: _HazardFeedSection.earthquake,
                card: _EarthquakeCard(
                  earthquake: eq,
                  nearestFamilyLabel: nearestMemberName(eq.lat, eq.lng),
                ),
              ),
            for (final gm in groundMovements)
              _HazardFeedItem(
                section: _HazardFeedSection.groundMovement,
                card: _GroundMovementCard(
                  item: gm,
                  nearestFamilyLabel: gm.hasCoordinates
                      ? nearestMemberName(gm.lat!, gm.lng!)
                      : null,
                ),
              ),
          ];

          final totalItems = allItems.length;
          final totalPages =
              totalItems == 0 ? 1 : (totalItems + _pageSize - 1) ~/ _pageSize;
          final safePage = _currentPage.clamp(0, totalPages - 1);
          final startIdx = safePage * _pageSize;
          final endIdx = (startIdx + _pageSize).clamp(0, totalItems);
          final pageItems = allItems.sublist(startIdx, endIdx);

          Widget buildSectionHeader(_HazardFeedSection section) {
            return switch (section) {
              _HazardFeedSection.volcano => _SectionHeading(
                  icon: Icons.volcano_rounded,
                  color: CuakColors.siagaFor(context),
                  title: 'Gunung Api Aktif (VAR / VEN / VONA)',
                ),
              _HazardFeedSection.earthquake => _SectionHeading(
                  icon: Icons.waves_rounded,
                  color: CuakColors.warnFor(context),
                  title: 'Kajian Gempa Bumi & Potensi Tsunami',
                ),
              _HazardFeedSection.groundMovement => _SectionHeading(
                  icon: Icons.terrain_rounded,
                  color: CuakColors.primaryInkFor(context),
                  title: 'Tanggapan Gerakan Tanah (Longsor)',
                ),
            };
          }

          final feedWidgets = <Widget>[];
          if (pageItems.isEmpty) {
            feedWidgets.addAll([
              buildSectionHeader(_HazardFeedSection.volcano),
              const SizedBox(height: 8),
              const _EmptyHint(
                'Tidak ada gunung api aktif dalam radius 150 km dari lokasi keluarga.',
              ),
              const SizedBox(height: 12),
              buildSectionHeader(_HazardFeedSection.earthquake),
              const SizedBox(height: 8),
              const _EmptyHint(
                'Tidak ada gempa bumi terbaru dalam radius relevan keluarga.',
              ),
            ]);
          } else {
            _HazardFeedSection? lastSection;
            for (final item in pageItems) {
              if (item.section != lastSection) {
                if (lastSection != null) {
                  feedWidgets.add(const SizedBox(height: 12));
                }
                feedWidgets.add(buildSectionHeader(item.section));
                feedWidgets.add(const SizedBox(height: 8));
                lastSection = item.section;
              }
              feedWidgets.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: item.card,
                ),
              );
            }
          }

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(hazardControllerProvider.notifier).refresh(),
            child: ListView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + kToolbarHeight + 12,
                16,
                112 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                LiquidGlassSegmentControl<bool>(
                  selectedValue: _onlyRelevant,
                  onChanged: (val) => setState(() {
                    _onlyRelevant = val;
                    _currentPage = 0;
                  }),
                  options: const [
                    LiquidGlassSegmentOption(
                      value: true,
                      icon: Icons.family_restroom_rounded,
                      label: 'Relevan Keluarga',
                    ),
                    LiquidGlassSegmentOption(
                      value: false,
                      icon: Icons.public_rounded,
                      label: 'Semua Nasional',
                    ),
                  ],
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
                ...feedWidgets,
                if (totalPages > 1) ...[
                  const SizedBox(height: 8),
                  LiquidGlassCard(
                    variant: LiquidGlassVariant.embossedCard,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Menampilkan ${startIdx + 1}–$endIdx dari $totalItems laporan',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: safePage > 0
                                    ? () => _goToPage(safePage - 1)
                                    : null,
                                icon: const Icon(
                                  Icons.chevron_left_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Sebelumnya',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '${safePage + 1} / $totalPages',
                                style: AppTheme.monoStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: CuakColors.navyInkFor(context),
                                ),
                              ),
                            ),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: safePage < totalPages - 1
                                    ? () => _goToPage(safePage + 1)
                                    : null,
                                iconAlignment: IconAlignment.end,
                                icon: const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Berikutnya',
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
                ],
              ],
            ),
          );
        },
      ),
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
    return LiquidGlassCard(
      variant: LiquidGlassVariant.embossedCard,
      padding: const EdgeInsets.all(14),
      child: Text(
        text,
        style: TextStyle(fontSize: 12.5, color: CuakColors.mutedFor(context)),
      ),
    );
  }
}

class _HazardDetailData {
  const _HazardDetailData({
    required this.statusLabel,
    required this.statusColor,
    required this.statusBg,
    required this.cornerAccent,
    required this.cornerAlpha,
    required this.title,
    required this.place,
    required this.tags,
    required this.description,
    required this.recommendationTitle,
    required this.recommendation,
    required this.footerNotes,
    this.nearestFamilyLabel,
  });

  final String statusLabel;
  final Color statusColor;
  final Color statusBg;
  final Color cornerAccent;
  final double cornerAlpha;
  final String title;
  final String place;
  final List<String> tags;
  final String description;
  final String recommendationTitle;
  final String recommendation;
  final List<String> footerNotes;
  final String? nearestFamilyLabel;
}

Future<void> _showHazardDetailDialog(
  BuildContext context,
  _HazardDetailData detail,
) {
  final muted = CuakColors.mutedFor(context);
  final primaryInk = CuakColors.primaryInkFor(context);
  final primarySoft = CuakColors.primarySoftFor(context);
  final warnColor = CuakColors.warnFor(context);
  final warnSoft = CuakColors.warnSoftFor(context);

  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final maxDialogHeight = MediaQuery.sizeOf(dialogContext).height * 0.82;
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: maxDialogHeight,
          ),
          child: LiquidGlassBox(
            variant: LiquidGlassVariant.panel,
            borderRadius: BorderRadius.circular(24),
            cornerAccentColor: detail.cornerAccent,
            cornerAccentAlpha: detail.cornerAlpha,
            cornerAccentRadius: 0.45,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: detail.statusBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: detail.statusColor.withValues(
                                    alpha: 0.30,
                                  ),
                                ),
                              ),
                              child: Text(
                                detail.statusLabel,
                                style: TextStyle(
                                  color: detail.statusColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Tutup',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              detail.title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.place_outlined,
                                  size: 15,
                                  color: muted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    detail.place,
                                    style:
                                        TextStyle(fontSize: 12.5, color: muted),
                                  ),
                                ),
                              ],
                            ),
                            if (detail.tags.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: detail.tags
                                    .map(
                                      (tag) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: CuakColors.offlineSoftFor(
                                            dialogContext,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          tag,
                                          style: AppTheme.monoStyle(
                                            fontSize: 11,
                                            color: CuakColors.inkFor(
                                              dialogContext,
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            if (detail.nearestFamilyLabel != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: primarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.person_pin_circle_rounded,
                                      size: 16,
                                      color: primaryInk,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Anggota terdekat: ${detail.nearestFamilyLabel}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: primaryInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Text(
                              'Detail Kejadian',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              detail.description,
                              style:
                                  const TextStyle(fontSize: 13, height: 1.4),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: warnSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: warnColor.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    detail.recommendationTitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: warnColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    detail.recommendation,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Theme.of(dialogContext)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (detail.footerNotes.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: detail.footerNotes
                                    .map(
                                      (note) => Text(
                                        note,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: muted,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HazardSummaryCard extends StatelessWidget {
  const _HazardSummaryCard({
    required this.detail,
    this.statusIcon,
  });

  final _HazardDetailData detail;
  final IconData? statusIcon;

  @override
  Widget build(BuildContext context) {
    final muted = CuakColors.mutedFor(context);
    final primaryInk = CuakColors.primaryInkFor(context);
    final primarySoft = CuakColors.primarySoftFor(context);

    return LiquidGlassCard(
      variant: LiquidGlassVariant.embossedCard,
      cornerAccentColor: detail.cornerAccent,
      cornerAccentAlpha: detail.cornerAlpha,
      cornerAccentRadius: 0.42,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showHazardDetailDialog(context, detail),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: detail.statusBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: detail.statusColor.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (statusIcon != null) ...[
                            Icon(
                              statusIcon,
                              size: 13.5,
                              color: detail.statusColor,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              detail.statusLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: detail.statusColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: muted,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                detail.title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.place_outlined, size: 14.5, color: muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      detail.place,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ),
                ],
              ),
              if (detail.nearestFamilyLabel != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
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
                          'Anggota terdekat: ${detail.nearestFamilyLabel}',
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
            ],
          ),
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
    final isDark = CuakColors.isDark(context);
    final badgeColor = volcano.statusLevel >= 4
        ? CuakColors.sosFor(context)
        : volcano.statusLevel == 3
            ? CuakColors.siagaFor(context)
            : volcano.statusLevel == 2
                ? CuakColors.warnFor(context)
                : CuakColors.safeFor(context);
    final cornerAccent = volcano.statusLevel <= 1
        ? (isDark ? CuakColors.darkSafe : CuakColors.safe)
        : badgeColor;

    return _HazardSummaryCard(
      detail: _HazardDetailData(
        statusLabel: volcano.statusLabel,
        statusColor: badgeColor,
        statusBg: badgeColor.withValues(alpha: 0.16),
        cornerAccent: cornerAccent,
        cornerAlpha: volcano.statusLevel <= 1
            ? (isDark ? 0.22 : 0.30)
            : (isDark ? 0.18 : 0.16),
        title: volcano.name,
        place: '${volcano.kabupaten} · ${volcano.province}',
        tags: [
          if (volcano.vonaColorCode != null) 'VONA: ${volcano.vonaColorCode}',
          if (volcano.elevationM > 0) '${volcano.elevationM} mdpl',
        ],
        description: volcano.varSummary,
        recommendationTitle: 'Rekomendasi Resmi PVMBG:',
        recommendation: volcano.recommendation,
        footerNotes: [
          volcano.updatedAtLabel,
          lowSignalMode
              ? '• CCTV nonaktif (Hemat Sinyal)'
              : '• Visual CCTV: ${volcano.visualImageUrl != null ? "Tersedia" : "Tidak tersedia"}',
        ],
        nearestFamilyLabel: nearestFamilyLabel,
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
    final isDark = CuakColors.isDark(context);
    final tsunamiColor = earthquake.tsunamiPotential
        ? CuakColors.sosFor(context)
        : CuakColors.safeFor(context);
    final tsunamiBg = earthquake.tsunamiPotential
        ? CuakColors.sosSoftFor(context)
        : CuakColors.safeSoftFor(context);
    final cornerAccent = earthquake.tsunamiPotential
        ? CuakColors.sosFor(context)
        : (isDark ? CuakColors.darkSafe : CuakColors.safe);

    return _HazardSummaryCard(
      statusIcon: earthquake.tsunamiPotential
          ? Icons.warning_rounded
          : Icons.check_circle_outline_rounded,
      detail: _HazardDetailData(
        statusLabel: earthquake.tsunamiPotential
            ? 'BERPOTENSI TSUNAMI'
            : 'Tidak Berpotensi Tsunami',
        statusColor: tsunamiColor,
        statusBg: tsunamiBg,
        cornerAccent: cornerAccent,
        cornerAlpha: earthquake.tsunamiPotential
            ? (isDark ? 0.18 : 0.16)
            : (isDark ? 0.22 : 0.30),
        title: earthquake.title,
        place: earthquake.location,
        tags: [
          'M ${earthquake.magnitude.toStringAsFixed(1).replaceAll(".", ",")}',
          'Kedalaman ${earthquake.depthKm.round()} km',
          earthquake.intensityMmi,
        ],
        description:
            'Gempa bumi berkekuatan M ${earthquake.magnitude.toStringAsFixed(1).replaceAll(".", ",")} pada kedalaman ${earthquake.depthKm.round()} km (${earthquake.intensityMmi}).',
        recommendationTitle: 'Rekomendasi Keselamatan:',
        recommendation: earthquake.recommendation,
        footerNotes: [earthquake.datetimeWib],
        nearestFamilyLabel: nearestFamilyLabel,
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
    final isDark = CuakColors.isDark(context);
    final vulnLower = item.vulnerability.toLowerCase();
    final (statusColor, statusSoft, cornerAccent, cornerAlpha) =
        vulnLower.contains('tinggi') || vulnLower.contains('awas')
            ? (
                CuakColors.sosFor(context),
                CuakColors.sosSoftFor(context),
                CuakColors.sosFor(context),
                isDark ? 0.18 : 0.16,
              )
            : (vulnLower.contains('rendah') || vulnLower.contains('aman'))
                ? (
                    CuakColors.safeFor(context),
                    CuakColors.safeSoftFor(context),
                    isDark ? CuakColors.darkSafe : CuakColors.safe,
                    isDark ? 0.22 : 0.30,
                  )
                : (
                    CuakColors.warnFor(context),
                    CuakColors.warnSoftFor(context),
                    CuakColors.warnFor(context),
                    isDark ? 0.18 : 0.18,
                  );

    return _HazardSummaryCard(
      detail: _HazardDetailData(
        statusLabel: 'Kerentanan ${item.vulnerability}',
        statusColor: statusColor,
        statusBg: statusSoft,
        cornerAccent: cornerAccent,
        cornerAlpha: cornerAlpha,
        title: item.title,
        place: 'Kec. ${item.district}, ${item.city}, ${item.province}',
        tags: [
          if (item.hasCoordinates)
            '${item.lat!.toStringAsFixed(4)}, ${item.lng!.toStringAsFixed(4)}',
        ],
        description: item.description,
        recommendationTitle: 'Rekomendasi PVMBG:',
        recommendation: item.recommendation,
        footerNotes: [item.datetimeLabel],
        nearestFamilyLabel: nearestFamilyLabel,
      ),
    );
  }
}
