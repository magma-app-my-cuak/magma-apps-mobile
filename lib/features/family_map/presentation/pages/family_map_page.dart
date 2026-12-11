import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../geohazard/data/repositories/geohazard_repository_impl.dart';
import '../../../hazard_info/presentation/providers/hazard_provider.dart';
import '../../../preparedness/domain/entities/important_place.dart';
import '../providers/family_controller.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/status_badge.dart';

/// Tab 1 (Beranda) — Peta keluarga full-screen CARTO Positron + WMS VSI PVMBG,
/// Floating Circle Switcher, Tombol Cepat SAYA AMAN / SOS (>=64dp), dan Draggable Family Sheet.
class FamilyMapPage extends ConsumerStatefulWidget {
  const FamilyMapPage({super.key});

  @override
  ConsumerState<FamilyMapPage> createState() => _FamilyMapPageState();
}

class _FamilyMapPageState extends ConsumerState<FamilyMapPage> {
  final MapController _mapController = MapController();
  bool _showVolcanoes = true;
  bool _showEarthquakes = true;
  bool _showAssembly = true;
  final Set<String> _enabledWmsIds = {
    for (final spec in kVsiWmsCatalog)
      if (spec.defaultEnabled) spec.id,
  };
  LatLng? _inspectedPoint;

  void _flyTo(double lat, double lng, {double zoom = 13.0}) {
    _mapController.move(LatLng(lat, lng), zoom);
  }

  Future<void> _handleSafeCheckIn() async {
    HapticFeedback.mediumImpact();
    final msg = await ref
        .read(familyControllerProvider.notifier)
        .sendSafeCheckIn();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: CuakColors.safe,
        action: SnackBarAction(
          label: 'Tambah Pesan',
          textColor: Colors.white,
          onPressed: _showQuickMessageDialog,
        ),
      ),
    );
  }

  Future<void> _showQuickMessageDialog() async {
    final ctrl = TextEditingController();
    const quickChips = [
      'Saya di rumah',
      'Sedang menuju titik kumpul',
      'Sudah di pengungsian',
    ];
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tambahkan Pesan Singkat (Opsional)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: quickChips
                  .map(
                    (text) => ActionChip(
                      label: Text(text),
                      onPressed: () => Navigator.pop(ctx, text),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLength: 140,
              decoration: const InputDecoration(
                hintText: 'Tulis kondisi singkat Anda (maks. 140 karakter)...',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Kirim Pesan Check-In'),
            ),
          ],
        ),
      ),
    );
    if (result != null && result.isNotEmpty) {
      final msg = await ref
          .read(familyControllerProvider.notifier)
          .sendSafeCheckIn(message: result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _confirmAndTriggerSos() async {
    HapticFeedback.heavyImpact();
    final session = ref.read(authControllerProvider).valueOrNull;
    final current = ref.read(familyControllerProvider).currentUser;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.sos_rounded, color: CuakColors.sos, size: 28),
            SizedBox(width: 8),
            Expanded(child: Text('Kirim Sinyal Darurat SOS?')),
          ],
        ),
        content: const Text(
          'Seluruh anggota grup akan menerima peringatan prioritas tinggi beserta koordinat GPS terakhir Anda.\n\nJika sinyal internet terputus, Anda juga dapat mengirim Fallback SMS darurat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx, false);
              final phone = session?.emergencyContact ?? '';
              final lat = current?.lat ?? -7.7829;
              final lng = current?.lng ?? 110.3670;
              final smsUri = Uri(
                scheme: 'sms',
                path: phone,
                queryParameters: {
                  'body':
                      'DARURAT SOS (Find My CUAK)! Saya butuh bantuan segera di lokasi: https://maps.google.com/?q=$lat,$lng',
                },
              );
              await launchUrl(smsUri);
            },
            icon: const Icon(Icons.sms_outlined, size: 16),
            label: const Text('Fallback SMS'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CuakColors.sos),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('KIRIM SOS'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final msg = await ref.read(familyControllerProvider.notifier).triggerSos();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: CuakColors.sos),
        );
      }
    }
  }

  /// Ketuk titik mana saja di peta → panggil REAL `GET /public/geohazard/my-location`.
  Future<void> _inspectMapCoordinate(LatLng point) async {
    setState(() => _inspectedPoint = point);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => _MapPointInspectSheet(point: point),
    );
  }

  void _showLayerSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Layer Peta MAGMA & Geohazard',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Basemap CARTO Positron & WMS langsung PVMBG (sama dengan Web Console).',
                  style: TextStyle(fontSize: 12, color: CuakColors.muted),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: _showVolcanoes,
                  title: const Text('Gunung Api Aktif (MAGMA)'),
                  secondary: const Icon(Icons.volcano_rounded, color: CuakColors.siaga),
                  onChanged: (v) {
                    setModalState(() => _showVolcanoes = v);
                    setState(() => _showVolcanoes = v);
                  },
                ),
                SwitchListTile(
                  value: _showEarthquakes,
                  title: const Text('Episenter Gempa Terkini'),
                  secondary: const Icon(Icons.waves_rounded, color: CuakColors.warn),
                  onChanged: (v) {
                    setModalState(() => _showEarthquakes = v);
                    setState(() => _showEarthquakes = v);
                  },
                ),
                SwitchListTile(
                  value: _showAssembly,
                  title: const Text('Titik Kumpul Keluarga'),
                  secondary: const Icon(Icons.flag_rounded, color: CuakColors.safe),
                  onChanged: (v) {
                    setModalState(() => _showAssembly = v);
                    setState(() => _showAssembly = v);
                  },
                ),
                const Divider(),
                ...kVsiWmsCatalog.map(
                  (spec) => SwitchListTile(
                    value: _enabledWmsIds.contains(spec.id),
                    title: Text(spec.label, style: const TextStyle(fontSize: 13.5)),
                    subtitle: Text(
                      'WMS: ${spec.qualifiedName}',
                      style: AppTheme.monoStyle(fontSize: 11, color: CuakColors.muted),
                    ),
                    onChanged: (v) {
                      setModalState(() {
                        if (v) {
                          _enabledWmsIds.add(spec.id);
                        } else {
                          _enabledWmsIds.remove(spec.id);
                        }
                      });
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(familyControllerProvider);
    final hazards = ref.watch(hazardControllerProvider).valueOrNull;
    final sortedMembers = workspace.sortedMembers;

    return Stack(
      children: [
        // ================= 1. FULL-SCREEN LIVE MAP (IDENTIK WEB: CARTO + VSI WMS) =================
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(
              AppConfig.defaultCenterLat,
              AppConfig.defaultCenterLng,
            ),
            initialZoom: AppConfig.defaultZoom,
            minZoom: 4,
            maxZoom: 19,
            onTap: (_, latLng) => _inspectMapCoordinate(latLng),
          ),
          children: [
            // Basemap CARTO Positron (sama dengan Web Console `fahmiy`)
            TileLayer(
              urlTemplate: AppConfig.cartoPositronTileUrl,
              subdomains: AppConfig.cartoSubdomains,
              userAgentPackageName: 'id.cuak.find_my_cuak',
              maxZoom: 19,
            ),

            // Layer WMS langsung dari Badan Geologi / PVMBG ESDM (sama dengan Web Console)
            for (final spec in kVsiWmsCatalog)
              if (_enabledWmsIds.contains(spec.id) && !workspace.lowSignalMode)
                TileLayer(
                  wmsOptions: WMSTileLayerOptions(
                    baseUrl: '${AppConfig.vsiWmsEndpoint}?',
                    layers: [spec.qualifiedName],
                    format: 'image/png',
                    transparent: true,
                    version: '1.1.1',
                    otherParameters: const {'tiled': 'true'},
                  ),
                  userAgentPackageName: 'id.cuak.find_my_cuak',
                ),

            // Radius visual KRB Gunung Merapi (sebagai referensi cepat saat zoom lokal)
            if (_showVolcanoes && hazards != null)
              CircleLayer(
                circles: [
                  for (final v in hazards.volcanoes.where((v) => v.statusLevel >= 3))
                    CircleMarker(
                      point: LatLng(v.lat, v.lng),
                      radius: v.statusLevel == 4 ? 6000 : 7000,
                      useRadiusInMeter: true,
                      color: CuakColors.sos.withValues(alpha: 0.14),
                      borderColor: CuakColors.sos.withValues(alpha: 0.6),
                      borderStrokeWidth: 1.5,
                    ),
                ],
              ),

            // Marker Gunung Api, Gempa, Titik Kumpul, dan Anggota Keluarga
            MarkerLayer(
              markers: [
                if (_showVolcanoes && hazards != null)
                  for (final v in hazards.volcanoes)
                    Marker(
                      point: LatLng(v.lat, v.lng),
                      width: 38,
                      height: 38,
                      child: Tooltip(
                        message: '${v.name} — ${v.statusLabel}',
                        child: Container(
                          decoration: BoxDecoration(
                            color: v.statusLevel >= 4
                                ? CuakColors.sos
                                : v.statusLevel == 3
                                    ? CuakColors.siaga
                                    : CuakColors.warn,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.volcano_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                if (_showEarthquakes && hazards != null)
                  for (final eq in hazards.earthquakes)
                    Marker(
                      point: LatLng(eq.lat, eq.lng),
                      width: 46,
                      height: 46,
                      child: Tooltip(
                        message: eq.title,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: eq.tsunamiPotential
                                ? CuakColors.sos
                                : CuakColors.warn,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            'M${eq.magnitude.toStringAsFixed(1)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                if (_showAssembly && workspace.primaryAssemblyPoint != null)
                  Marker(
                    point: LatLng(
                      workspace.primaryAssemblyPoint!.lat,
                      workspace.primaryAssemblyPoint!.lng,
                    ),
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message:
                          'Titik Kumpul: ${workspace.primaryAssemblyPoint!.label}',
                      child: Container(
                        decoration: BoxDecoration(
                          color: CuakColors.safe,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 6),
                          ],
                        ),
                        child: const Icon(
                          Icons.flag_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                if (_inspectedPoint != null)
                  Marker(
                    point: _inspectedPoint!,
                    width: 28,
                    height: 28,
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      color: CuakColors.navy,
                      size: 28,
                    ),
                  ),
                // Family Member Avatar Markers
                for (final m in sortedMembers.where((m) => m.hasCoordinates))
                  Marker(
                    point: LatLng(m.lat!, m.lng!),
                    width: 98,
                    height: 70,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () {
                        ref
                            .read(familyControllerProvider.notifier)
                            .selectMember(m.userId);
                        _flyTo(m.lat!, m.lng!, zoom: 13.5);
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => MemberDetailSheet(memberId: m.userId),
                        );
                      },
                      child: Semantics(
                        label: '${m.displayName}, ${m.displayStatus.label}',
                        button: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: MemberStatusBadge.foregroundFor(
                                    m.displayStatus,
                                  ),
                                  width: 3,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 17,
                                backgroundColor: MemberStatusBadge.foregroundFor(
                                  m.displayStatus,
                                ),
                                child: Text(
                                  m.initials,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: CuakColors.border),
                              ),
                              child: Text(
                                m.displayName.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: CuakColors.obsidian,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),

        // ================= 2. TOP FLOATING CIRCLE BAR =================
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    // Circle Switcher Dropdown Pill
                    Expanded(
                      child: Material(
                        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
                        elevation: 2,
                        borderRadius: BorderRadius.circular(999),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: workspace.activeGroupId,
                              isDense: true,
                              icon: const Icon(Icons.keyboard_arrow_down_rounded),
                              items: workspace.groups
                                  .map(
                                    (g) => DropdownMenuItem(
                                      value: g.id,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.groups_rounded,
                                            size: 18,
                                            color: CuakColors.primaryStrong,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              g.name,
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
                                if (id != null) {
                                  ref
                                      .read(familyControllerProvider.notifier)
                                      .selectGroup(id);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Layer Toggle Button
                    _MapCircleIconButton(
                      icon: Icons.layers_rounded,
                      tooltip: 'Layer Peta MAGMA',
                      onTap: _showLayerSheet,
                    ),
                    const SizedBox(width: 6),
                    // Update My GPS Button
                    _MapCircleIconButton(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Perbarui GPS Saya',
                      onTap: () async {
                        final msg = await ref
                            .read(familyControllerProvider.notifier)
                            .updateMyLocationFromGps();
                        final me = ref.read(familyControllerProvider).currentUser;
                        if (me != null && me.hasCoordinates) {
                          _flyTo(me.lat!, me.lng!, zoom: 13.5);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(msg)));
                        }
                      },
                    ),
                  ],
                ),
                // Banner status offline / pending queue / stale (PRD F-02 AC & F-08)
                if (!workspace.isOnline ||
                    workspace.pendingQueue.isNotEmpty ||
                    workspace.statusBannerMessage != null)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: CuakColors.obsidian.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          workspace.isOnline
                              ? Icons.cloud_upload_rounded
                              : Icons.wifi_off_rounded,
                          color: Colors.amberAccent,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            !workspace.isOnline
                                ? 'Mode Sinyal Lemah — menampilkan data terakhir (${GeoUtils.formatRelativeTime(workspace.lastUpdatedAt)}).'
                                : workspace.pendingQueue.isNotEmpty
                                    ? '${workspace.pendingQueue.length} laporan menunggu sinyal untuk dikirim otomatis.'
                                    : workspace.statusBannerMessage!,
                            style: const TextStyle(color: Colors.white, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // ================= 3. DRAGGABLE FAMILY BOTTOM SHEET + TOMBOL SAYA AMAN & SOS =================
        DraggableScrollableSheet(
          initialChildSize: 0.36,
          minChildSize: 0.24,
          maxChildSize: 0.78,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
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
                              color: CuakColors.border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 12),
                          // TOMBOL DARURAT UTAMA >= 64dp (PRD FR-05.1 & FR-05.2)
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: SizedBox(
                                  height: 64,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: CuakColors.safe,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: _handleSafeCheckIn,
                                    icon: const Icon(Icons.verified_user_rounded, size: 22),
                                    label: const Column(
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
                                child: SizedBox(
                                  height: 64,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: CuakColors.sos,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: _confirmAndTriggerSos,
                                    onLongPress: _confirmAndTriggerSos,
                                    icon: const Icon(Icons.sos_rounded, size: 20),
                                    label: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'SOS',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Text(
                                          'Darurat',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 10),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Header daftar anggota + Ping Keluarga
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
                                      '${workspace.respondedSafeCount} dari ${sortedMembers.length} konfirmasi aman · Ketuk peta utk cek KRB',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: CuakColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (workspace.activeGroup.isCoordinator)
                                TextButton.icon(
                                  onPressed: () async {
                                    await ref
                                        .read(familyControllerProvider.notifier)
                                        .sendFamilyPing();
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Ping Keluarga dikirim — menunggu konfirmasi seluruh anggota.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.campaign_rounded,
                                    size: 18,
                                    color: CuakColors.primaryStrong,
                                  ),
                                  label: const Text(
                                    'Ping',
                                    style: TextStyle(
                                      color: CuakColors.primaryStrong,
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
                        final statusColor =
                            MemberStatusBadge.foregroundFor(m.displayStatus);
                        return InkWell(
                          onTap: () {
                            ref
                                .read(familyControllerProvider.notifier)
                                .selectMember(m.userId);
                            if (m.hasCoordinates) {
                              _flyTo(m.lat!, m.lng!, zoom: 13.5);
                            }
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) =>
                                  MemberDetailSheet(memberId: m.userId),
                            );
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: m.displayStatus == MemberDisplayStatus.sos
                                    ? CuakColors.sos
                                    : CuakColors.border,
                                width: m.displayStatus == MemberDisplayStatus.sos
                                    ? 1.8
                                    : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 21,
                                  backgroundColor: statusColor,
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
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: CuakColors.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Text(
                                            GeoUtils.formatRelativeTime(m.recordedAt),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: CuakColors.muted,
                                            ),
                                          ),
                                          if (m.batteryPct != null) ...[
                                            const Text(' · ',
                                                style: TextStyle(color: CuakColors.muted)),
                                            Icon(
                                              Icons.battery_std_rounded,
                                              size: 13,
                                              color: m.batteryPct! <= 25
                                                  ? CuakColors.sos
                                                  : CuakColors.muted,
                                            ),
                                            Text(
                                              '${m.batteryPct}%',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: CuakColors.muted,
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
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: CuakColors.siaga,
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
        ),
      ],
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
        onPressed: onTap,
        icon: Icon(icon, color: CuakColors.navy),
      ),
    );
  }
}

/// Sheet inspeksi titik peta real-time ke `GET /public/geohazard/my-location` + simpan Titik Kumpul!
class _MapPointInspectSheet extends ConsumerStatefulWidget {
  const _MapPointInspectSheet({required this.point});
  final LatLng point;

  @override
  ConsumerState<_MapPointInspectSheet> createState() =>
      _MapPointInspectSheetState();
}

class _MapPointInspectSheetState extends ConsumerState<_MapPointInspectSheet> {
  bool _loading = true;
  String? _error;
  dynamic _assessment;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final res = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: widget.point.latitude,
          lng: widget.point.longitude,
        );
    if (!mounted) return;
    res.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (data) => setState(() {
        _loading = false;
        _assessment = data;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cek Risiko Lokasi (MAGMA Live)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              'lat: ${widget.point.latitude.toStringAsFixed(5)}, lng: ${widget.point.longitude.toStringAsFixed(5)}',
              style: AppTheme.monoStyle(fontSize: 11.5, color: CuakColors.muted),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(_error!, style: const TextStyle(color: CuakColors.sos))
            else ...[
              Text(
                _assessment.areaLabel as String,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                _assessment.humanSummary as String,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: (_assessment.isSafeForAssemblyPoint as bool)
                      ? CuakColors.safe
                      : CuakColors.sos,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  final saved = await ref
                      .read(familyControllerProvider.notifier)
                      .addAndValidatePlace(
                        category: PlaceCategory.assemblyPoint,
                        label: 'Titik Kumpul (${_assessment.kabKota ?? "Baru"})',
                        address: _assessment.areaLabel as String,
                        lat: widget.point.latitude,
                        lng: widget.point.longitude,
                        isAssemblyPoint: true,
                      );
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Titik Kumpul "${saved.label}" disimpan (${saved.validationStatus.label}).',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.flag_rounded),
                label: Text(
                  (_assessment.isSafeForAssemblyPoint as bool)
                      ? 'Simpan sebagai Titik Kumpul (Aman ✓)'
                      : 'Simpan Titik Kumpul (Peringatan Zona Rawan)',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
