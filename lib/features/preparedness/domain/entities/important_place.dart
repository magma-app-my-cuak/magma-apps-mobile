import '../../../geohazard/domain/entities/geohazard_assessment.dart';

enum PlaceCategory {
  home,
  school,
  office,
  parentsHouse,
  assemblyPoint,
  other;

  String get label => switch (this) {
        PlaceCategory.home => 'Rumah',
        PlaceCategory.school => 'Sekolah',
        PlaceCategory.office => 'Kantor',
        PlaceCategory.parentsHouse => 'Rumah Orang Tua',
        PlaceCategory.assemblyPoint => 'Titik Kumpul Evakuasi',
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
      validationStatus: validationStatus ?? this.validationStatus,
      geohazard: geohazard ?? this.geohazard,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'label': label,
        'address': address,
        'lat': lat,
        'lng': lng,
        'is_assembly_point': isAssemblyPoint,
        'validation_status': validationStatus.name,
        'geohazard': geohazard?.toJson(),
      };

  factory ImportantPlace.fromJson(Map<String, dynamic> json) {
    return ImportantPlace(
      id: json['id'].toString(),
      category: PlaceCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => PlaceCategory.other,
      ),
      label: json['label']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      isAssemblyPoint: json['is_assembly_point'] == true,
      validationStatus: PlaceValidationStatus.values.firstWhere(
        (e) => e.name == json['validation_status'],
        orElse: () => PlaceValidationStatus.unchecked,
      ),
      geohazard: json['geohazard'] is Map<String, dynamic>
          ? GeohazardAssessment.fromCacheJson(
              json['geohazard'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
