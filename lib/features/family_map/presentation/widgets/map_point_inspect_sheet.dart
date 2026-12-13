import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';
import '../../../preparedness/domain/entities/important_place.dart';
import '../../../preparedness/presentation/providers/places_controller.dart';

/// Sheet inspeksi titik peta real-time ke `GET /public/geohazard/my-location` + simpan Titik Kumpul.
class MapPointInspectSheet extends ConsumerStatefulWidget {
  const MapPointInspectSheet({super.key, required this.point});
  final LatLng point;

  @override
  ConsumerState<MapPointInspectSheet> createState() =>
      _MapPointInspectSheetState();
}

class _MapPointInspectSheetState extends ConsumerState<MapPointInspectSheet> {
  bool _loading = true;
  String? _error;
  GeohazardAssessment? _assessment;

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
    final muted = CuakColors.mutedFor(context);
    final assessment = _assessment;

    return LiquidGlassBox(
      variant: LiquidGlassVariant.panel,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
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
              style: AppTheme.monoStyle(fontSize: 11.5, color: muted),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: CuakColors.sosFor(context)),
              )
            else if (assessment != null) ...[
              Text(
                assessment.areaLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                assessment.humanSummary,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: assessment.isSafeForAssemblyPoint
                      ? CuakColors.safeFor(context)
                      : CuakColors.sosFor(context),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  final saved = await ref
                      .read(placesControllerProvider.notifier)
                      .addAndValidatePlace(
                        category: PlaceCategory.assemblyPoint,
                        label: 'Titik Kumpul (${assessment.kabKota ?? "Baru"})',
                        address: assessment.areaLabel,
                        lat: widget.point.latitude,
                        lng: widget.point.longitude,
                        isAssemblyPoint: true,
                      );
                  if (context.mounted) {
                    Navigator.pop(context);
                    showAppToast(
                      context,
                      message:
                          'Titik Kumpul "${saved.label}" disimpan (${saved.validationStatus.label}).',
                      icon: Icons.flag_rounded,
                      accentColor: CuakColors.safeInk,
                    );
                  }
                },
                icon: const Icon(Icons.flag_rounded),
                label: Text(
                  assessment.isSafeForAssemblyPoint
                      ? 'Simpan sebagai Titik Kumpul (Aman ✓)'
                      : 'Simpan Titik Kumpul (Peringatan Zona Rawan)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
        ),
      ),
    );
  }
}
