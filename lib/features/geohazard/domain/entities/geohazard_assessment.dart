/// Hasil analisis 5 kawasan bahaya geologi dari `GET /public/geohazard/my-location` (PRD F-03).
class GeohazardAssessment {
  const GeohazardAssessment({
    required this.lat,
    required this.lng,
    required this.checkedAt,
    this.provinsi,
    this.kabKota,
    this.volcanoKrbName,
    this.volcanoKrbLevel,
    this.volcanoKrbRemark,
    this.volcanoAdvisoryName,
    this.volcanoAdvisoryRemark,
    this.groundMovementLevel,
    this.groundMovementRemark,
    this.earthquakeClass,
    this.earthquakeMmi,
    this.tsunamiLevel,
    this.tsunamiArea,
    this.isFromCache = false,
  });

  final double lat;
  final double lng;
  final DateTime checkedAt;
  final String? provinsi;
  final String? kabKota;

  // 1. KRB Gunung Api (indga 1..3)
  final String? volcanoKrbName;
  final int? volcanoKrbLevel;
  final String? volcanoKrbRemark;

  // 2. Advisory Gunung Api (Lahar / Rombakan)
  final String? volcanoAdvisoryName;
  final String? volcanoAdvisoryRemark;

  // 3. Zona Kerentanan Gerakan Tanah
  final String? groundMovementLevel;
  final String? groundMovementRemark;

  // 4. KRB Gempa Bumi (MMI)
  final String? earthquakeClass;
  final String? earthquakeMmi;

  // 5. KRB Tsunami
  final String? tsunamiLevel;
  final String? tsunamiArea;

  final bool isFromCache;

  bool get hasVolcanoHazard =>
      volcanoKrbName != null && volcanoKrbName!.isNotEmpty;

  bool get hasVolcanoAdvisory =>
      volcanoAdvisoryName != null && volcanoAdvisoryName!.isNotEmpty;

  bool get hasHighLandslideHazard {
    final lvl = (groundMovementLevel ?? '').toLowerCase();
    return lvl.contains('tinggi') || lvl.contains('menengah');
  }

  bool get hasHighEarthquakeHazard {
    final cls = (earthquakeClass ?? '').toLowerCase();
    return cls.contains('tinggi');
  }

  bool get hasTsunamiHazard => tsunamiLevel != null && tsunamiLevel!.isNotEmpty;

  /// Menentukan apakah titik masuk dalam minimal satu kawasan rawan bahaya utama (PRD FR-03.6 / AC).
  bool get isInHazardZone =>
      hasVolcanoHazard ||
      hasVolcanoAdvisory ||
      hasHighLandslideHazard ||
      hasTsunamiHazard;

  /// Layak untuk titik kumpul evakuasi (di luar KRB gunung api, lahar, tsunami, dan longsor tinggi).
  bool get isSafeForAssemblyPoint =>
      !hasVolcanoHazard &&
      !hasVolcanoAdvisory &&
      !hasTsunamiHazard &&
      !(groundMovementLevel ?? '').toLowerCase().contains('tinggi');

  String get areaLabel {
    final parts = [kabKota, provinsi].where((e) => e != null && e.isNotEmpty);
    return parts.isEmpty ? 'Wilayah Indonesia' : parts.join(', ');
  }

  String get humanSummary {
    final alerts = <String>[];
    if (hasVolcanoHazard) {
      final levelRoman = switch (volcanoKrbLevel) {
        3 => 'III',
        2 => 'II',
        1 => 'I',
        _ => '',
      };
      alerts.add('KRB $levelRoman $volcanoKrbName'.trim());
    }
    if (hasVolcanoAdvisory) {
      alerts.add('Advisory $volcanoAdvisoryName');
    }
    if (hasTsunamiHazard) {
      alerts.add('KRB Tsunami ($tsunamiLevel)');
    }
    if (hasHighLandslideHazard) {
      alerts.add('Gerakan Tanah $groundMovementLevel');
    }
    if (alerts.isEmpty) {
      return 'Di luar KRB utama (${earthquakeClass != null ? "KRB Gempa $earthquakeClass" : "risiko rendah"})';
    }
    return 'Berada di ${alerts.join(" · ")}';
  }

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'checked_at': checkedAt.toIso8601String(),
        'provinsi': provinsi,
        'kab_kota': kabKota,
        'volcano_krb_name': volcanoKrbName,
        'volcano_krb_level': volcanoKrbLevel,
        'volcano_krb_remark': volcanoKrbRemark,
        'volcano_advisory_name': volcanoAdvisoryName,
        'volcano_advisory_remark': volcanoAdvisoryRemark,
        'ground_movement_level': groundMovementLevel,
        'ground_movement_remark': groundMovementRemark,
        'earthquake_class': earthquakeClass,
        'earthquake_mmi': earthquakeMmi,
        'tsunami_level': tsunamiLevel,
        'tsunami_area': tsunamiArea,
      };

  factory GeohazardAssessment.fromCacheJson(Map<String, dynamic> json) {
    return GeohazardAssessment(
      lat: _parseDouble(json['lat']) ?? 0.0,
      lng: _parseDouble(json['lng']) ?? 0.0,
      checkedAt: DateTime.tryParse(json['checked_at']?.toString() ?? '') ??
          DateTime.now(),
      provinsi: json['provinsi']?.toString(),
      kabKota: json['kab_kota']?.toString(),
      volcanoKrbName: json['volcano_krb_name']?.toString(),
      volcanoKrbLevel: _parseInt(json['volcano_krb_level']),
      volcanoKrbRemark: json['volcano_krb_remark']?.toString(),
      volcanoAdvisoryName: json['volcano_advisory_name']?.toString(),
      volcanoAdvisoryRemark: json['volcano_advisory_remark']?.toString(),
      groundMovementLevel: json['ground_movement_level']?.toString(),
      groundMovementRemark: json['ground_movement_remark']?.toString(),
      earthquakeClass: json['earthquake_class']?.toString(),
      earthquakeMmi: json['earthquake_mmi']?.toString(),
      tsunamiLevel: json['tsunami_level']?.toString(),
      tsunamiArea: json['tsunami_area']?.toString(),
      isFromCache: true,
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
