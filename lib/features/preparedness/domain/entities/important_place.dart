import '../../../geohazard/domain/entities/geohazard_assessment.dart';

enum PlaceCategory {
  assemblyPoint,
  home,
  shelter,
  hospital,
  school,
  office,
  parentsHouse,
  other;

  String get apiValue => switch (this) {
        PlaceCategory.assemblyPoint => 'assembly_point',
        PlaceCategory.home => 'home',
        PlaceCategory.shelter => 'shelter',
        PlaceCategory.hospital => 'hospital',
        PlaceCategory.school => 'school',
        PlaceCategory.office => 'office',
        PlaceCategory.parentsHouse => 'parents_house',
        PlaceCategory.other => 'other',
      };

  static PlaceCategory fromApi(String? raw) {
    switch (raw?.trim()) {
      case 'assembly_point':
      case 'assemblyPoint':
        return PlaceCategory.assemblyPoint;
      case 'home':
        return PlaceCategory.home;
      case 'shelter':
        return PlaceCategory.shelter;
      case 'hospital':
        return PlaceCategory.hospital;
      case 'school':
        return PlaceCategory.school;
      case 'office':
        return PlaceCategory.office;
      case 'parents_house':
      case 'parentsHouse':
        return PlaceCategory.parentsHouse;
      case 'other':
      default:
        return PlaceCategory.other;
    }
  }

  String get label => switch (this) {
        PlaceCategory.assemblyPoint => 'Titik Kumpul Evakuasi',
        PlaceCategory.home => 'Rumah',
        PlaceCategory.shelter => 'Tempat Pengungsian',
        PlaceCategory.hospital => 'Rumah Sakit / Puskesmas',
        PlaceCategory.school => 'Sekolah',
        PlaceCategory.office => 'Kantor',
        PlaceCategory.parentsHouse => 'Rumah Orang Tua',
        PlaceCategory.other => 'Lainnya',
      };
}

enum PlaceValidationStatus {
  verifiedSafe,
  inHazardZone,
  unchecked;

  String get label => switch (this) {
        PlaceValidationStatus.verifiedSafe => 'Tervalidasi Aman',
        PlaceValidationStatus.inHazardZone => 'Berada di Zona Rawan',
        PlaceValidationStatus.unchecked => 'Belum Diperiksa',
      };
}

class ImportantPlace {
  const ImportantPlace({
    required this.id,
    required this.category,
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
    this.isAssemblyPoint = false,
    this.radiusM = 100.0,
    this.familyId,
    this.createdBy,
    this.createdAt,
    this.validationStatus = PlaceValidationStatus.unchecked,
    this.geohazard,
  });

  final String id;
  final PlaceCategory category;
  final String label;
  final String address;
  final double lat;
  final double lng;
  final bool isAssemblyPoint;
  final double radiusM;
  final String? familyId;
  final String? createdBy;
  final DateTime? createdAt;
  final PlaceValidationStatus validationStatus;
  final GeohazardAssessment? geohazard;

  ImportantPlace copyWith({
    String? id,
    PlaceCategory? category,
    String? label,
    String? address,
    double? lat,
    double? lng,
    bool? isAssemblyPoint,
    double? radiusM,
    String? familyId,
    String? createdBy,
    DateTime? createdAt,
    PlaceValidationStatus? validationStatus,
    GeohazardAssessment? geohazard,
  }) {
    return ImportantPlace(
      id: id ?? this.id,
      category: category ?? this.category,
      label: label ?? this.label,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      isAssemblyPoint: isAssemblyPoint ?? this.isAssemblyPoint,
      radiusM: radiusM ?? this.radiusM,
      familyId: familyId ?? this.familyId,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      validationStatus: validationStatus ?? this.validationStatus,
      geohazard: geohazard ?? this.geohazard,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.apiValue,
        'label': label,
        'address': address,
        'lat': lat,
        'lng': lng,
        'is_assembly_point': isAssemblyPoint,
        'radius_m': radiusM,
        'family_id': familyId,
        'created_by': createdBy,
        'created_at': createdAt?.toIso8601String(),
        'validation_status': validationStatus.name,
        'geohazard': geohazard?.toJson(),
      };

  factory ImportantPlace.fromJson(Map<String, dynamic> json) {
    final rawGeo = json['geohazard'];
    final category = PlaceCategory.fromApi(json['category']?.toString());
    return ImportantPlace(
      id: json['id']?.toString() ?? '',
      category: category,
      label: (json['label'] ?? json['name'])?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      lat: _parseDouble(json['lat']) ?? 0.0,
      lng: _parseDouble(json['lng']) ?? 0.0,
      isAssemblyPoint: json['is_assembly_point'] == true ||
          category == PlaceCategory.assemblyPoint,
      radiusM: _parseDouble(json['radius_m']) ?? 100.0,
      familyId: json['family_id']?.toString(),
      createdBy: json['created_by']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      validationStatus: PlaceValidationStatus.values.firstWhere(
        (e) => e.name == json['validation_status'],
        orElse: () => PlaceValidationStatus.unchecked,
      ),
      geohazard: rawGeo is Map
          ? GeohazardAssessment.fromCacheJson(Map<String, dynamic>.from(rawGeo))
          : null,
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
