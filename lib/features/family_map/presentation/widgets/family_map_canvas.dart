import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/map/cached_tile_provider.dart';
import '../../../hazard_info/domain/entities/hazard_entities.dart';
import '../../../preparedness/domain/entities/important_place.dart';
import '../../domain/entities/family_entities.dart';
import 'status_badge.dart';

class FamilyMapCanvas extends StatelessWidget {
  const FamilyMapCanvas({
    super.key,
    required this.mapController,
    required this.sortedMembers,
    required this.enabledWmsIds,
    required this.lowSignalMode,
    required this.showVolcanoes,
    required this.showEarthquakes,
    required this.showAssembly,
    required this.onTapMap,
    required this.onTapMember,
    this.hazards,
    this.primaryAssemblyPoint,
    this.inspectedPoint,
  });

  final MapController mapController;
  final List<FamilyMember> sortedMembers;
  final Set<String> enabledWmsIds;
  final bool lowSignalMode;
  final bool showVolcanoes;
  final bool showEarthquakes;
  final bool showAssembly;
  final HazardSnapshot? hazards;
  final ImportantPlace? primaryAssemblyPoint;
  final LatLng? inspectedPoint;
  final void Function(LatLng point) onTapMap;
  final void Function(FamilyMember member) onTapMember;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: const LatLng(
          AppConfig.defaultCenterLat,
          AppConfig.defaultCenterLng,
        ),
        initialZoom: AppConfig.defaultZoom,
        minZoom: 4,
        maxZoom: 19,
        onTap: (_, latLng) => onTapMap(latLng),
      ),
      children: [
        // Basemap CARTO Positron (disk-cached 7 hari agar ringan & hemat kuota)
        TileLayer(
          urlTemplate: AppConfig.cartoPositronTileUrl,
          subdomains: AppConfig.cartoSubdomains,
          userAgentPackageName: 'id.cuak.find_my_cuak',
          maxZoom: 19,
          tileProvider: CuakCachedTileProvider.create(),
          panBuffer: 0,
          keepBuffer: 2,
          evictErrorTileStrategy:
              EvictErrorTileStrategy.notVisibleRespectMargin,
        ),

        // Layer WMS langsung dari Badan Geologi / PVMBG ESDM (disk-cached)
        for (final spec in kVsiWmsCatalog)
          if (enabledWmsIds.contains(spec.id) && !lowSignalMode)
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
              tileProvider: CuakCachedTileProvider.create(),
              panBuffer: 0,
              keepBuffer: 1,
              evictErrorTileStrategy:
                  EvictErrorTileStrategy.notVisibleRespectMargin,
            ),

        // Radius visual KRB Gunung Merapi / status >= 3
        if (showVolcanoes && hazards != null)
          CircleLayer(
            circles: [
              for (final v in hazards!.volcanoes.where((v) => v.statusLevel >= 3))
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
            if (showVolcanoes && hazards != null)
              for (final v in hazards!.volcanoes)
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
            if (showEarthquakes && hazards != null)
              for (final eq in hazards!.earthquakes)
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
            if (showAssembly && primaryAssemblyPoint != null)
              Marker(
                point: LatLng(
                  primaryAssemblyPoint!.lat,
                  primaryAssemblyPoint!.lng,
                ),
                width: 40,
                height: 40,
                child: Tooltip(
                  message: 'Titik Kumpul: ${primaryAssemblyPoint!.label}',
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
                      color: CuakColors.safeOnColor,
                      size: 20,
                    ),
                  ),
                ),
              ),
            if (inspectedPoint != null)
              Marker(
                point: inspectedPoint!,
                width: 28,
                height: 28,
                child: const Icon(
                  Icons.add_location_alt_rounded,
                  color: CuakColors.navy,
                  size: 28,
                ),
              ),
            // Family Member Avatar Markers (high contrast over light CARTO tiles per design.md)
            for (final m in sortedMembers.where((m) => m.hasCoordinates))
              Marker(
                point: LatLng(m.lat!, m.lng!),
                width: 98,
                height: 70,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => onTapMember(m),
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
                              color: MemberStatusBadge.avatarBackgroundFor(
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
                            backgroundColor:
                                MemberStatusBadge.avatarBackgroundFor(
                              m.displayStatus,
                            ),
                            child: Text(
                              m.initials,
                              style: TextStyle(
                                color: MemberStatusBadge.avatarForegroundFor(
                                  m.displayStatus,
                                ),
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
    );
  }
}
