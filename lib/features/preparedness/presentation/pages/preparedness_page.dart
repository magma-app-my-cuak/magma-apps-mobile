import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/map/cached_tile_provider.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../family_map/domain/entities/family_entities.dart';
import '../../../family_map/presentation/providers/family_workspace_controller.dart';
import '../../../family_map/presentation/providers/offline_sync_controller.dart';
import '../../../offline_guide/domain/entities/offline_safety_guide.dart';
import '../../domain/entities/important_place.dart';
import '../providers/places_controller.dart';

/// Tab 3 (Siaga) — Places & Titik Kumpul Tervalidasi KRB (F-06), Log Darurat (F-05.7),
/// serta Panduan Keselamatan & Kontak Darurat Offline (F-08).
class PreparednessPage extends ConsumerStatefulWidget {
  const PreparednessPage({super.key});

  @override
  ConsumerState<PreparednessPage> createState() => _PreparednessPageState();
}

class _PreparednessPageState extends ConsumerState<PreparednessPage> {
  int _segment = 0; // 0: Lokasi, 1: Log Darurat, 2: Panduan Offline

  Future<void> _openAddPlaceDialog() async {
    final result = await showDialog<_AddPlaceInput>(
      context: context,
      builder: (_) => const _AddPlaceDialog(),
    );

    if (result == null) return;
    final lat = result.lat;
    final lng = result.lng;
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180 ||
        result.label.trim().isEmpty) {
      if (mounted) {
        showAppToast(
          context,
          message:
              'Isi nama lokasi serta koordinat lat (-90..90) & lng (-180..180) yang valid.',
          icon: Icons.warning_amber_rounded,
          accentColor: CuakColors.warn,
        );
      }
      return;
    }

    final place = await ref
        .read(placesControllerProvider.notifier)
        .addAndValidatePlace(
          category: result.category,
          label: result.label.trim(),
          address: result.address.trim(),
          lat: lat,
          lng: lng,
          isAssemblyPoint: result.isAssembly,
        );
    if (mounted) {
      showAppToast(
        context,
        message:
            '${place.label}: ${place.validationStatus.label} (${place.geohazard?.humanSummary ?? "Offline"})',
        icon: Icons.add_location_alt_rounded,
        accentColor: CuakColors.safeInk,
      );
    }
  }

  Future<void> _navigateTo(double lat, double lng) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callHotline(String number) async {
    await launchUrl(Uri.parse('tel:$number'));
  }

  Future<void> _confirmDeletePlace(ImportantPlace place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Lokasi?'),
        content: Text(
          'Hapus "${place.label}" dari daftar lokasi penting keluarga?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CuakColors.sos,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final err = await ref
        .read(placesControllerProvider.notifier)
        .deletePlace(place.id);
    if (mounted) {
      showAppToast(
        context,
        message: err ?? 'Lokasi "${place.label}" dihapus.',
        icon: err != null
            ? Icons.error_outline_rounded
            : Icons.delete_outline_rounded,
        accentColor: err != null ? CuakColors.sos : CuakColors.primaryStrong,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final placesState = ref.watch(placesControllerProvider);
    final workspace = ref.watch(familyWorkspaceControllerProvider);
    final offlineSync = ref.watch(offlineSyncControllerProvider);
    final guideRepo = ref.watch(offlineGuideRepositoryProvider);

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: LiquidGlassAppBar(
          title: const Text(
            'Siaga & Kesiapsiagaan',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            if (_segment == 0)
              IconButton(
                tooltip: 'Tambah Lokasi / Titik Kumpul',
                onPressed: _openAddPlaceDialog,
                color: CuakColors.primaryInkFor(context),
                icon: const Icon(Icons.add_location_alt_rounded),
              ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + kToolbarHeight + 8,
                16,
                8,
              ),
              child: LiquidGlassSegmentControl<int>(
                selectedValue: _segment,
                onChanged: (val) => setState(() => _segment = val),
                options: const [
                  LiquidGlassSegmentOption(value: 0, label: 'Lokasi'),
                  LiquidGlassSegmentOption(value: 1, label: 'Log Darurat'),
                  LiquidGlassSegmentOption(value: 2, label: 'Offline'),
                ],
              ),
            ),
          Expanded(
            child: switch (_segment) {
              0 => _buildPlacesTab(context, placesState),
              1 => _buildTimelineTab(context, workspace, offlineSync),
              _ => _buildOfflineGuideTab(
                  context,
                  guideRepo.getEmergencyHotlines(),
                  guideRepo.getSafetyGuides(),
                ),
            },
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildPlacesTab(BuildContext context, PlacesState placesState) {
    final safeColor = CuakColors.safeFor(context);
    final safeSoft = CuakColors.safeSoftFor(context);
    final sosColor = CuakColors.sosFor(context);
    final sosSoft = CuakColors.sosSoftFor(context);
    final offlineColor = CuakColors.offlineFor(context);
    final offlineSoft = CuakColors.offlineSoftFor(context);
    final primaryInk = CuakColors.primaryInkFor(context);
    final primarySoft = CuakColors.primarySoftFor(context);
    final muted = CuakColors.mutedFor(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        ...placesState.places.map((p) {
          final statusColor = switch (p.validationStatus) {
            PlaceValidationStatus.verifiedSafe => safeColor,
            PlaceValidationStatus.inHazardZone => sosColor,
            PlaceValidationStatus.unchecked => offlineColor,
          };
          final statusBg = switch (p.validationStatus) {
            PlaceValidationStatus.verifiedSafe => safeSoft,
            PlaceValidationStatus.inHazardZone => sosSoft,
            PlaceValidationStatus.unchecked => offlineSoft,
          };

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LiquidGlassCard(
              variant: LiquidGlassVariant.embossedCard,
              borderColor: p.isAssemblyPoint ? safeColor : null,
              rimWidth: p.isAssemblyPoint ? 1.8 : 1.15,
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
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
                                  color:
                                      p.isAssemblyPoint ? safeSoft : primarySoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  p.isAssemblyPoint
                                      ? '⚑ TITIK KUMPUL UTAMA'
                                      : p.category.label.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        p.isAssemblyPoint ? safeColor : primaryInk,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  p.validationStatus.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus Lokasi',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: muted,
                          ),
                          onPressed: () => _confirmDeletePlace(p),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      p.label,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      p.address,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      p.geohazard?.humanSummary ??
                          'Tekan validasi ulang untuk memeriksa via /public/geohazard/my-location.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: CuakColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            onPressed: () => _navigateTo(p.lat, p.lng),
                            icon: const Icon(
                              Icons.directions_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'Arahkan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(placesControllerProvider.notifier)
                                  .revalidatePlace(p.id);
                              if (!context.mounted) return;
                              showAppToast(
                                context,
                                message:
                                    'Rapor KRB "${p.label}" diperbarui dari MAGMA.',
                                icon: Icons.fact_check_rounded,
                                accentColor: CuakColors.primaryStrong,
                              );
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text(
                              'Validasi Ulang',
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
        }),
        FilledButton.icon(
          onPressed: _openAddPlaceDialog,
          icon: const Icon(Icons.add_location_alt_rounded),
          label: const Text(
            'Tambah Lokasi Penting / Titik Kumpul',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineTab(
    BuildContext context,
    FamilyWorkspaceState workspace,
    OfflineSyncState offlineSync,
  ) {
    final safeColor = CuakColors.safeFor(context);
    final sosColor = CuakColors.sosFor(context);
    final warnColor = CuakColors.warnFor(context);
    final navyInk = CuakColors.navyInkFor(context);
    final muted = CuakColors.mutedFor(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (offlineSync.pendingQueue.isNotEmpty) ...[
          LiquidGlassCard(
            variant: LiquidGlassVariant.embossedCard,
            tintColor: warnColor,
            borderColor: warnColor.withValues(alpha: 0.38),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.cloud_upload_rounded, color: warnColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${offlineSync.pendingQueue.length} check-in/SOS tersimpan lokal menunggu sinyal.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: warnColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final count = await ref
                        .read(familyWorkspaceControllerProvider.notifier)
                        .flushOfflineQueue();
                    if (!context.mounted) return;
                    showAppToast(
                      context,
                      message: '$count antrean berhasil disinkronkan.',
                      icon: Icons.cloud_done_rounded,
                      accentColor: CuakColors.safeInk,
                    );
                  },
                  child: const Text('Kirim'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        ...workspace.timeline.map((entry) {
          final color = switch (entry.type) {
            EmergencyLogType.safeCheckIn ||
            EmergencyLogType.sosResolved =>
              safeColor,
            EmergencyLogType.sosTriggered => sosColor,
            EmergencyLogType.hazardAlert => warnColor,
            EmergencyLogType.familyPing ||
            EmergencyLogType.placeAdded =>
              navyInk,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiquidGlassCard(
              variant: LiquidGlassVariant.embossedCard,
              child: ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.16),
                  child: Icon(
                    entry.type == EmergencyLogType.sosTriggered
                        ? Icons.sos_rounded
                        : entry.type == EmergencyLogType.safeCheckIn
                            ? Icons.check_circle_rounded
                            : entry.type == EmergencyLogType.familyPing
                                ? Icons.campaign_rounded
                                : entry.type == EmergencyLogType.placeAdded
                                    ? Icons.place_rounded
                                    : Icons.warning_amber_rounded,
                    color: color,
                    size: 19,
                  ),
                ),
                title: Text(
                  entry.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(
                      entry.description,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${GeoUtils.formatRelativeTime(entry.createdAt)}${entry.isPendingOffline ? " · Menunggu sinyal" : ""}',
                      style: AppTheme.monoStyle(
                        fontSize: 11,
                        color: entry.isPendingOffline ? warnColor : muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildOfflineGuideTab(
    BuildContext context,
    List<EmergencyHotline> hotlines,
    List<OfflineSafetyGuide> guides,
  ) {
    final isDark = CuakColors.isDark(context);
    final safeColor = CuakColors.safeFor(context);
    final safeSoft = CuakColors.safeSoftFor(context);
    final sosColor = CuakColors.sosFor(context);
    final sosSoft = CuakColors.sosSoftFor(context);
    final border = CuakColors.borderFor(context);
    final muted = CuakColors.mutedFor(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: safeSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: safeColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(Icons.offline_pin_rounded, color: safeColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tersedia 100% tanpa internet — dibundel langsung di perangkat (Sumber: PVMBG & BNPB).',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: safeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LiquidGlassCard(
          variant: LiquidGlassVariant.embossedCard,
          cornerAccentColor: sosColor,
          cornerAccentAlpha: isDark ? 0.16 : 0.12,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: sosSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: sosColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(
                      Icons.phone_in_talk_rounded,
                      size: 18,
                      color: sosColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nomor Darurat Cepat (Panggilan Langsung)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ketuk layanan di bawah untuk panggilan cepat 24 jam',
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < hotlines.length; i++) ...[
                _EmergencyHotlineTile(
                  hotline: hotlines[i],
                  isDark: isDark,
                  sosColor: sosColor,
                  sosSoft: sosSoft,
                  borderColor: border,
                  mutedColor: muted,
                  onTap: () => _callHotline(hotlines[i].number),
                ),
                if (i < hotlines.length - 1) const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Panduan Keselamatan Geologi',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ...guides.map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiquidGlassCard(
              variant: LiquidGlassVariant.embossedCard,
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text(
                  g.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  'Sumber: ${g.source}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  _GuideSection('Sebelum Bencana', g.beforeSteps),
                  const SizedBox(height: 8),
                  _GuideSection('Saat Bencana', g.duringSteps),
                  const SizedBox(height: 8),
                  _GuideSection('Setelah Bencana', g.afterSteps),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AddPlaceInput {
  const _AddPlaceInput({
    required this.category,
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
    required this.isAssembly,
  });

  final PlaceCategory category;
  final String label;
  final String address;
  final double? lat;
  final double? lng;
  final bool isAssembly;
}

class _AddPlaceDialog extends StatefulWidget {
  const _AddPlaceDialog();

  @override
  State<_AddPlaceDialog> createState() => _AddPlaceDialogState();
}

class _AddPlaceDialogState extends State<_AddPlaceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _labelCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _latCtrl = TextEditingController(text: '-7.7200');
  final _lngCtrl = TextEditingController(text: '110.3550');
  PlaceCategory _category = PlaceCategory.assemblyPoint;
  bool _isAssembly = true;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  double? _parseCoordinate(String raw) {
    return double.tryParse(raw.trim().replaceAll(',', '.'));
  }

  Future<void> _openMapPinPicker() async {
    final parsedLat = _parseCoordinate(_latCtrl.text);
    final parsedLng = _parseCoordinate(_lngCtrl.text);
    final validLat = parsedLat != null &&
            parsedLat.isFinite &&
            parsedLat >= -90 &&
            parsedLat <= 90
        ? parsedLat
        : AppConfig.defaultCenterLat;
    final validLng = parsedLng != null &&
            parsedLng.isFinite &&
            parsedLng >= -180 &&
            parsedLng <= 180
        ? parsedLng
        : AppConfig.defaultCenterLng;
    final initialPoint = LatLng(validLat, validLng);
    FocusScope.of(context).unfocus();

    final picked = await showDialog<LatLng>(
      context: context,
      builder: (_) => _MapPinPickerDialog(initialPoint: initialPoint),
    );
    if (picked != null && mounted) {
      setState(() {
        _latCtrl.text = picked.latitude.toStringAsFixed(5);
        _lngCtrl.text = picked.longitude.toStringAsFixed(5);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Tambah & Validasi Lokasi'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<PlaceCategory>(
              value: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: PlaceCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(
                        c.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _category = v;
                    _isAssembly = v == PlaceCategory.assemblyPoint;
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openMapPinPicker,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text(
                  'Pilih di Peta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      errorMaxLines: 2,
                    ),
                    validator: (value) {
                      final parsed = _parseCoordinate(value ?? '');
                      if (parsed == null ||
                          !parsed.isFinite ||
                          parsed < -90 ||
                          parsed > 90) {
                        return 'Lat -90..90';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      errorMaxLines: 2,
                    ),
                    validator: (value) {
                      final parsed = _parseCoordinate(value ?? '');
                      if (parsed == null ||
                          !parsed.isFinite ||
                          parsed < -180 ||
                          parsed > 180) {
                        return 'Lng -180..180';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _labelCtrl,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Nama Lokasi',
                hintText: 'Contoh: Lapangan Denggung / Rumah',
                counterText: '',
                errorMaxLines: 2,
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Nama lokasi wajib diisi.';
                }
                if (trimmed.length > 120) {
                  return 'Nama lokasi maksimal 120 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'Alamat (opsional)',
                counterText: '',
                errorMaxLines: 2,
              ),
              validator: (value) {
                if ((value?.trim().length ?? 0) > 255) {
                  return 'Alamat maksimal 255 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              value: _isAssembly,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Jadikan Titik Kumpul Utama',
                style: TextStyle(fontSize: 13),
              ),
              onChanged: (v) => setState(() => _isAssembly = v ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _AddPlaceInput(
                category: _category,
                label: _labelCtrl.text.trim(),
                address: _addressCtrl.text.trim(),
                lat: _parseCoordinate(_latCtrl.text),
                lng: _parseCoordinate(_lngCtrl.text),
                isAssembly: _isAssembly,
              ),
            );
          },
          child: const Text('Validasi via MAGMA'),
        ),
      ],
    );
  }
}

class _MapPinPickerDialog extends ConsumerStatefulWidget {
  const _MapPinPickerDialog({required this.initialPoint});

  final LatLng initialPoint;

  @override
  ConsumerState<_MapPinPickerDialog> createState() =>
      _MapPinPickerDialogState();
}

class _MapPinPickerDialogState extends ConsumerState<_MapPinPickerDialog> {
  late final MapController _mapController;
  late LatLng _selectedPoint;
  bool _locating = false;
  String? _locationWarning;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _selectedPoint = widget.initialPoint;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _locationWarning = null;
    });
    try {
      final snapshot =
          await ref.read(locationGatewayProvider).captureCurrentLocation();
      if (!mounted) return;
      if (snapshot == null) {
        setState(() {
          _locationWarning =
              'Lokasi GPS belum tersedia. Pastikan izin lokasi & GPS aktif.';
        });
        return;
      }
      final target = LatLng(snapshot.lat, snapshot.lng);
      setState(() {
        _locationWarning = null;
        _selectedPoint = target;
      });
      _mapController.move(target, 15);
    } finally {
      if (mounted) {
        setState(() => _locating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = CuakColors.borderFor(context);
    final muted = CuakColors.mutedFor(context);
    final navyInk = CuakColors.navyInkFor(context);
    final warnColor = CuakColors.warnFor(context);
    final warnSoft = CuakColors.warnSoftFor(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 540, maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 400;
              final mapBox = ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedPoint,
                      initialZoom: 14,
                      minZoom: 4,
                      maxZoom: 19,
                      onTap: (_, latLng) => setState(() {
                        _locationWarning = null;
                        _selectedPoint = latLng;
                      }),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: AppConfig.cartoPositronTileUrl,
                        subdomains: AppConfig.cartoSubdomains,
                        userAgentPackageName: 'id.cuak.find_my_cuak',
                        maxZoom: 19,
                        tileProvider: CuakCachedTileProvider.create(),
                        panBuffer: 0,
                        keepBuffer: 2,
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedPoint,
                            width: 40,
                            height: 40,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: CuakColors.sos,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );

              final contentColumn = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pilih Pin Lokasi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text(
                    'Ketuk peta untuk menempatkan pin koordinat.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 8),
                  if (compact)
                    SizedBox(height: 150, child: mapBox)
                  else
                    Expanded(child: mapBox),
                  if (_locationWarning != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: warnSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: warnColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.gps_off_rounded,
                            size: 16,
                            color: warnColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _locationWarning!,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: warnColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.monoStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: navyInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _locating ? null : _useMyLocation,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: _locating
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location_rounded, size: 16),
                        label: const Text(
                          'Lokasi Saya',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FilledButton(
                          onPressed: () =>
                              Navigator.pop(context, _selectedPoint),
                          child: const Text(
                            'Gunakan Lokasi Ini',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              if (compact) {
                return SingleChildScrollView(child: contentColumn);
              }
              return contentColumn;
            },
          ),
        ),
      ),
    );
  }
}

class _EmergencyHotlineTile extends StatelessWidget {
  const _EmergencyHotlineTile({
    required this.hotline,
    required this.isDark,
    required this.sosColor,
    required this.sosSoft,
    required this.borderColor,
    required this.mutedColor,
    required this.onTap,
  });

  final EmergencyHotline hotline;
  final bool isDark;
  final Color sosColor;
  final Color sosSoft;
  final Color borderColor;
  final Color mutedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : borderColor.withValues(alpha: 0.75),
            ),
          ),
          child: Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 52, minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: sosSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: sosColor.withValues(alpha: 0.25)),
                ),
                alignment: Alignment.center,
                child: Text(
                  hotline.number,
                  style: AppTheme.monoStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: sosColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hotline.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hotline.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: mutedColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: sosSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.call_rounded,
                  size: 18,
                  color: sosColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  const _GuideSection(this.title, this.items);
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            color: CuakColors.primaryInkFor(context),
          ),
        ),
        const SizedBox(height: 4),
        ...items.map(
          (step) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• $step', style: const TextStyle(fontSize: 12.5)),
          ),
        ),
      ],
    );
  }
}
