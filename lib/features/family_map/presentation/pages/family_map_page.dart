import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../core/config/app_config.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../hazard_info/presentation/providers/hazard_provider.dart';
import '../../../preparedness/presentation/providers/places_controller.dart';
import '../providers/family_workspace_controller.dart';
import '../providers/offline_sync_controller.dart';
import '../widgets/family_action_sheet.dart';
import '../widgets/family_map_canvas.dart';
import '../widgets/floating_circle_bar.dart';
import '../widgets/map_layers_sheet.dart';
import '../widgets/map_point_inspect_sheet.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/quick_checkin_message_sheet.dart';

/// Tab 1 (Beranda) — Koordinator peta keluarga CARTO Positron + WMS VSI PVMBG,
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
        .read(familyWorkspaceControllerProvider.notifier)
        .sendSafeCheckIn();
    if (!mounted) return;
    showAppToast(
      context,
      message: msg,
      icon: Icons.verified_user_rounded,
      accentColor: CuakColors.safeInk,
      actionLabel: 'Tambah Pesan',
      onAction: _showQuickMessageDialog,
    );
  }

  Future<void> _showQuickMessageDialog() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const QuickCheckinMessageSheet(),
    );
    if (result != null && result.isNotEmpty) {
      final msg = await ref
          .read(familyWorkspaceControllerProvider.notifier)
          .sendSafeCheckIn(message: result);
      if (mounted) {
        showAppToast(
          context,
          message: msg,
          icon: Icons.verified_user_rounded,
          accentColor: CuakColors.safeInk,
        );
      }
    }
  }

  Future<void> _confirmAndTriggerSos() async {
    HapticFeedback.heavyImpact();
    final session = ref.read(authControllerProvider).valueOrNull;
    final current = ref.read(familyWorkspaceControllerProvider).currentUser;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.sos_rounded,
              color: CuakColors.sosFor(ctx),
              size: 28,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Kirim Sinyal Darurat SOS?')),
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
            style: FilledButton.styleFrom(
              backgroundColor: CuakColors.sos,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('KIRIM SOS'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final msg = await ref
          .read(familyWorkspaceControllerProvider.notifier)
          .triggerSos();
      if (mounted) {
        showAppToast(
          context,
          message: msg,
          icon: Icons.sos_rounded,
          accentColor: CuakColors.sos,
        );
      }
    }
  }

  /// Ketuk titik mana saja di peta → panggil REAL `GET /public/geohazard/my-location`.
  Future<void> _inspectMapCoordinate(LatLng point) async {
    setState(() => _inspectedPoint = point);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => MapPointInspectSheet(point: point),
    );
  }

  void _showLayerSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => MapLayersSheet(
        showVolcanoes: _showVolcanoes,
        showEarthquakes: _showEarthquakes,
        showAssembly: _showAssembly,
        enabledWmsIds: _enabledWmsIds,
        onChanged: ({
          required showVolcanoes,
          required showEarthquakes,
          required showAssembly,
          required enabledWmsIds,
        }) {
          setState(() {
            _showVolcanoes = showVolcanoes;
            _showEarthquakes = showEarthquakes;
            _showAssembly = showAssembly;
            _enabledWmsIds
              ..clear()
              ..addAll(enabledWmsIds);
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workspace = ref.watch(familyWorkspaceControllerProvider);
    final offlineSync = ref.watch(offlineSyncControllerProvider);
    final places = ref.watch(placesControllerProvider);
    final hazards = ref.watch(hazardControllerProvider).valueOrNull;
    final sortedMembers = workspace.sortedMembers;

    return Stack(
      children: [
        FamilyMapCanvas(
          mapController: _mapController,
          sortedMembers: sortedMembers,
          enabledWmsIds: _enabledWmsIds,
          lowSignalMode: workspace.lowSignalMode,
          showVolcanoes: _showVolcanoes,
          showEarthquakes: _showEarthquakes,
          showAssembly: _showAssembly,
          hazards: hazards,
          primaryAssemblyPoint: places.primaryAssemblyPoint,
          inspectedPoint: _inspectedPoint,
          onTapMap: _inspectMapCoordinate,
          onTapMember: (m) {
            ref
                .read(familyWorkspaceControllerProvider.notifier)
                .selectMember(m.userId);
            if (m.hasCoordinates) {
              _flyTo(m.lat!, m.lng!, zoom: 13.5);
            }
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => MemberDetailSheet(memberId: m.userId),
            );
          },
        ),
        FloatingCircleBar(
          groups: workspace.groups,
          activeGroupId: workspace.activeGroupId,
          isOnline: offlineSync.isOnline,
          pendingCount: offlineSync.pendingQueue.length,
          lastUpdatedAt: workspace.lastUpdatedAt,
          statusBannerMessage: workspace.statusBannerMessage,
          onSelectGroup: (id) {
            ref
                .read(familyWorkspaceControllerProvider.notifier)
                .selectGroup(id);
          },
        ),
        FamilyActionSheet(
          sortedMembers: sortedMembers,
          respondedSafeCount: workspace.respondedSafeCount,
          isCoordinator: workspace.activeGroup?.isCoordinator ?? false,
          onSafeCheckIn: _handleSafeCheckIn,
          onTriggerSos: _confirmAndTriggerSos,
          onOpenLayers: _showLayerSheet,
          onUpdateGps: () async {
            final msg = await ref
                .read(familyWorkspaceControllerProvider.notifier)
                .updateMyLocationFromGps();
            final me =
                ref.read(familyWorkspaceControllerProvider).currentUser;
            if (me != null && me.hasCoordinates) {
              _flyTo(me.lat!, me.lng!, zoom: 13.5);
            }
            if (context.mounted) {
              showAppToast(
                context,
                message: msg,
                icon: Icons.my_location_rounded,
                accentColor: CuakColors.primaryStrong,
              );
            }
          },
          onSendPing: () async {
            await ref
                .read(familyWorkspaceControllerProvider.notifier)
                .sendFamilyPing();
            if (context.mounted) {
              showAppToast(
                context,
                message:
                    'Ping Keluarga dikirim — menunggu konfirmasi seluruh anggota.',
                icon: Icons.campaign_rounded,
                accentColor: CuakColors.primaryStrong,
              );
            }
          },
          onTapMember: (m) {
            ref
                .read(familyWorkspaceControllerProvider.notifier)
                .selectMember(m.userId);
            if (m.hasCoordinates) {
              _flyTo(m.lat!, m.lng!, zoom: 13.5);
            }
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => MemberDetailSheet(memberId: m.userId),
            );
          },
        ),
      ],
    );
  }
}
