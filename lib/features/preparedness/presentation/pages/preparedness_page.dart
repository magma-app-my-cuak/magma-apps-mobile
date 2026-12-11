import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../family_map/domain/entities/family_entities.dart';
import '../../../family_map/presentation/providers/family_controller.dart';
import '../../../offline_guide/data/offline_safety_guides.dart';
import '../../domain/entities/important_place.dart';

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
    final labelCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final latCtrl = TextEditingController(text: '-7.7200');
    final lngCtrl = TextEditingController(text: '110.3550');
    var category = PlaceCategory.assemblyPoint;
    var isAssembly = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah & Validasi Lokasi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<PlaceCategory>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: PlaceCategory.values
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() {
                        category = v;
                        isAssembly = v == PlaceCategory.assemblyPoint;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lokasi',
                    hintText: 'Contoh: Lapangan Denggung / Rumah',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: 'Alamat (opsional)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Latitude'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Longitude'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: isAssembly,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Jadikan Titik Kumpul Utama',
                    style: TextStyle(fontSize: 13),
                  ),
                  onChanged: (v) => setDialogState(() => isAssembly = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Validasi via MAGMA'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final lat = double.tryParse(latCtrl.text.trim().replaceAll(',', '.'));
      final lng = double.tryParse(lngCtrl.text.trim().replaceAll(',', '.'));
      if (lat == null || lng == null || labelCtrl.text.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Isi nama lokasi serta koordinat lat/lng yang valid.'),
            ),
          );
        }
        return;
      }

      final place = await ref
          .read(familyControllerProvider.notifier)
          .addAndValidatePlace(
            category: category,
            label: labelCtrl.text,
            address: addressCtrl.text,
            lat: lat,
            lng: lng,
            isAssemblyPoint: isAssembly,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${place.label}: ${place.validationStatus.label} (${place.geohazard?.humanSummary ?? "Offline"})',
            ),
          ),
        );
      }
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

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(familyControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Siaga & Kesiapsiagaan',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_segment == 0)
            IconButton(
              tooltip: 'Tambah Lokasi / Titik Kumpul',
              onPressed: _openAddPlaceDialog,
              icon: const Icon(Icons.add_location_alt_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Lokasi')),
                ButtonSegment(value: 1, label: Text('Log Darurat')),
                ButtonSegment(value: 2, label: Text('Offline')),
              ],
              selected: {_segment},
              onSelectionChanged: (s) => setState(() => _segment = s.first),
            ),
          ),
          Expanded(
            child: switch (_segment) {
              0 => _buildPlacesTab(workspace),
              1 => _buildTimelineTab(workspace),
              _ => _buildOfflineGuideTab(),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPlacesTab(FamilyWorkspaceState workspace) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        ...workspace.places.map((p) {
          final statusColor = switch (p.validationStatus) {
            PlaceValidationStatus.verifiedSafe => CuakColors.safe,
            PlaceValidationStatus.inHazardZone => CuakColors.sos,
            PlaceValidationStatus.unchecked => CuakColors.offline,
          };
          final statusBg = switch (p.validationStatus) {
            PlaceValidationStatus.verifiedSafe => CuakColors.safeSoft,
            PlaceValidationStatus.inHazardZone => CuakColors.sosSoft,
            PlaceValidationStatus.unchecked => CuakColors.offlineSoft,
          };

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: p.isAssemblyPoint ? CuakColors.safe : CuakColors.border,
                  width: p.isAssemblyPoint ? 1.8 : 1,
                ),
              ),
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
                            color: p.isAssemblyPoint
                                ? CuakColors.safeSoft
                                : CuakColors.primarySoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            p.isAssemblyPoint
                                ? '⚑ TITIK KUMPUL UTAMA'
                                : p.category.label.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: p.isAssemblyPoint
                                  ? CuakColors.safe
                                  : CuakColors.primaryStrong,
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
                            borderRadius: BorderRadius.circular(99),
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
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: CuakColors.muted,
                      ),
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
                          child: OutlinedButton.icon(
                            onPressed: () => _navigateTo(p.lat, p.lng),
                            icon: const Icon(Icons.directions_rounded, size: 17),
                            label: const Text('Arahkan'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(familyControllerProvider.notifier)
                                  .revalidatePlace(p.id);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Rapor KRB "${p.label}" diperbarui dari MAGMA.',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text('Validasi Ulang'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        FilledButton.icon(
          onPressed: _openAddPlaceDialog,
          icon: const Icon(Icons.add_location_alt_rounded),
          label: const Text('Tambah Lokasi Penting / Titik Kumpul'),
        ),
      ],
    );
  }

  Widget _buildTimelineTab(FamilyWorkspaceState workspace) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (workspace.pendingQueue.isNotEmpty) ...[
          Card(
            color: CuakColors.warnSoft,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.cloud_upload_rounded, color: CuakColors.warn),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${workspace.pendingQueue.length} check-in/SOS tersimpan lokal menunggu sinyal.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: CuakColors.warn,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final count = await ref
                          .read(familyControllerProvider.notifier)
                          .flushOfflineQueue();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$count antrean berhasil disinkronkan.')),
                        );
                      }
                    },
                    child: const Text('Kirim'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        ...workspace.timeline.map((entry) {
          final color = switch (entry.type) {
            EmergencyLogType.safeCheckIn ||
            EmergencyLogType.sosResolved =>
              CuakColors.safe,
            EmergencyLogType.sosTriggered => CuakColors.sos,
            EmergencyLogType.hazardAlert => CuakColors.warn,
            EmergencyLogType.familyPing => CuakColors.navy,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(
                    entry.type == EmergencyLogType.sosTriggered
                        ? Icons.sos_rounded
                        : entry.type == EmergencyLogType.safeCheckIn
                            ? Icons.check_circle_rounded
                            : entry.type == EmergencyLogType.familyPing
                                ? Icons.campaign_rounded
                                : Icons.warning_amber_rounded,
                    color: color,
                    size: 19,
                  ),
                ),
                title: Text(
                  entry.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(entry.description, style: const TextStyle(fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Text(
                      '${GeoUtils.formatRelativeTime(entry.createdAt)}${entry.isPendingOffline ? " · Menunggu sinyal" : ""}',
                      style: AppTheme.monoStyle(
                        fontSize: 11,
                        color: entry.isPendingOffline
                            ? CuakColors.warn
                            : CuakColors.muted,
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

  Widget _buildOfflineGuideTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CuakColors.safeSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: CuakColors.safe.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.offline_pin_rounded, color: CuakColors.safe),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tersedia 100% tanpa internet — dibundel langsung di perangkat (Sumber: PVMBG & BNPB).',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CuakColors.safe,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Nomor Darurat Cepat (Panggilan Langsung)',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kEmergencyHotlines
              .map(
                (h) => ActionChip(
                  avatar: const Icon(Icons.call_rounded, size: 16, color: CuakColors.sos),
                  label: Text('${h.number} · ${h.label}'),
                  onPressed: () => _callHotline(h.number),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'Panduan Keselamatan Geologi',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ...kOfflineSafetyGuides.map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ExpansionTile(
                title: Text(
                  g.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  'Sumber: ${g.source}',
                  style: const TextStyle(fontSize: 11.5, color: CuakColors.muted),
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
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            color: CuakColors.primaryStrong,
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
