class VolcanoInfo {
  const VolcanoInfo({
    required this.code,
    required this.name,
    required this.province,
    required this.kabupaten,
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.statusLevel, // 1..4
    required this.varSummary,
    required this.recommendation,
    required this.updatedAtLabel,
    this.visualImageUrl,
    this.helicorderUrl,
    this.vonaColorCode,
  });

  final String code;
  final String name;
  final String province;
  final String kabupaten;
  final double lat;
  final double lng;
  final int elevationM;
  final int statusLevel;
  final String varSummary;
  final String recommendation;
  final String updatedAtLabel;
  final String? visualImageUrl;
  final String? helicorderUrl;
  final String? vonaColorCode;

  String get statusLabel => switch (statusLevel) {
        4 => 'Level IV (Awas)',
        3 => 'Level III (Siaga)',
        2 => 'Level II (Waspada)',
        _ => 'Level I (Normal)',
      };
}

class EarthquakeInfo {
  const EarthquakeInfo({
    required this.id,
    required this.title,
    required this.magnitude,
    required this.depthKm,
    required this.lat,
    required this.lng,
    required this.location,
    required this.intensityMmi,
    required this.tsunamiPotential,
    required this.recommendation,
    required this.datetimeWib,
  });

  final String id;
  final String title;
  final double magnitude;
  final double depthKm;
  final double lat;
  final double lng;
  final String location;
  final String intensityMmi;
  final bool tsunamiPotential;
  final String recommendation;
  final String datetimeWib;
}

class GroundMovementInfo {
  const GroundMovementInfo({
    required this.id,
    required this.title,
    required this.province,
    required this.city,
    required this.district,
    this.lat,
    this.lng,
    required this.vulnerability,
    required this.description,
    required this.recommendation,
    required this.datetimeLabel,
  });

  final String id;
  final String title;
  final String province;
  final String city;
  final String district;
  final double? lat;
  final double? lng;
  final String vulnerability;
  final String description;
  final String recommendation;
  final String datetimeLabel;

  bool get hasCoordinates => lat != null && lng != null;
}

enum HazardSourceMode {
  backendLive,
  backendSimulation,
  magmaProxy,
  localReference;

  String get label => switch (this) {
        HazardSourceMode.backendLive => 'Live Backend MAGMA',
        HazardSourceMode.backendSimulation => 'Simulasi Backend (Seed)',
        HazardSourceMode.magmaProxy => 'Live Proxy MAGMA',
        HazardSourceMode.localReference => 'Data Referensi Lokal',
      };
}

class HazardSnapshot {
  const HazardSnapshot({
    required this.volcanoes,
    required this.earthquakes,
    required this.groundMovements,
    required this.fetchedAt,
    required this.sourceMode,
    this.isStale = false,
  });

  final List<VolcanoInfo> volcanoes;
  final List<EarthquakeInfo> earthquakes;
  final List<GroundMovementInfo> groundMovements;
  final DateTime fetchedAt;
  final HazardSourceMode sourceMode;
  final bool isStale;
}
