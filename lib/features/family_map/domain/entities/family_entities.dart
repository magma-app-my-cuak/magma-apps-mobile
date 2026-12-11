import '../../../../core/utils/geo_utils.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';

enum LocationSharingMode {
  always,
  emergencyOnly,
  paused;

  String get label => switch (this) {
        LocationSharingMode.always => 'Berkala (Otomatis)',
        LocationSharingMode.emergencyOnly => 'Hanya Saat Darurat',
        LocationSharingMode.paused => 'Dijeda Sementara',
      };

  String get description => switch (this) {
        LocationSharingMode.always =>
          'Lokasi diperbarui otomatis di latar belakang agar keluarga tenang.',
        LocationSharingMode.emergencyOnly =>
          'Lokasi hanya dikirim saat menekan Saya Aman, SOS, atau membalas Ping.',
        LocationSharingMode.paused =>
          'Berbagi lokasi dihentikan sementara sampai Anda menyalakannya lagi.',
      };
}

class FamilyGroup {
  const FamilyGroup({
    required this.id,
    required this.name,
    required this.role,
    required this.inviteCode,
    this.inviteExpiresAt,
  });

  final String id;
  final String name;
  final String role; // coordinator | member
  final String inviteCode;
  final DateTime? inviteExpiresAt;

  bool get isCoordinator => role == 'coordinator';

  FamilyGroup copyWith({
    String? id,
    String? name,
    String? role,
    String? inviteCode,
    DateTime? inviteExpiresAt,
  }) {
    return FamilyGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      inviteCode: inviteCode ?? this.inviteCode,
      inviteExpiresAt: inviteExpiresAt ?? this.inviteExpiresAt,
    );
  }
}

class FamilyMember {
  const FamilyMember({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.sosActive,
    required this.safetyStatus,
    required this.locationFreshness,
    this.lat,
    this.lng,
    this.recordedAt,
    this.checkInAt,
    this.batteryPct,
    this.locationLabel,
    this.latestMessage,
    this.phone,
    this.activeSosId,
    this.sharingMode = LocationSharingMode.always,
    this.geohazard,
    this.hasUnansweredPing = false,
  });

  final String userId;
  final String displayName;
  final String role; // coordinator | member
  final bool sosActive;
  final String safetyStatus; // safe | sos | unconfirmed
  final String locationFreshness; // fresh | stale | unknown
  final double? lat;
  final double? lng;
  final DateTime? recordedAt;
  final DateTime? checkInAt;
  final int? batteryPct;
  final String? locationLabel;
  final String? latestMessage;
  final String? phone;
  final String? activeSosId;
  final LocationSharingMode sharingMode;
  final GeohazardAssessment? geohazard;
  final bool hasUnansweredPing;

  bool get hasCoordinates => lat != null && lng != null;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  MemberDisplayStatus get displayStatus => resolveMemberDisplayStatus(
        sosActive: sosActive,
        backendSafetyStatus: safetyStatus,
        locationFreshness: locationFreshness,
        isInHazardZone: geohazard?.isInHazardZone ?? false,
        hasUnansweredPing: hasUnansweredPing,
      );

  FamilyMember copyWith({
    String? userId,
    String? displayName,
    String? role,
    bool? sosActive,
    String? safetyStatus,
    String? locationFreshness,
    double? lat,
    double? lng,
    DateTime? recordedAt,
    DateTime? checkInAt,
    int? batteryPct,
    String? locationLabel,
    String? latestMessage,
    String? phone,
    String? activeSosId,
    LocationSharingMode? sharingMode,
    GeohazardAssessment? geohazard,
    bool? hasUnansweredPing,
  }) {
    return FamilyMember(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      sosActive: sosActive ?? this.sosActive,
      safetyStatus: safetyStatus ?? this.safetyStatus,
      locationFreshness: locationFreshness ?? this.locationFreshness,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      recordedAt: recordedAt ?? this.recordedAt,
      checkInAt: checkInAt ?? this.checkInAt,
      batteryPct: batteryPct ?? this.batteryPct,
      locationLabel: locationLabel ?? this.locationLabel,
      latestMessage: latestMessage ?? this.latestMessage,
      phone: phone ?? this.phone,
      activeSosId: activeSosId ?? this.activeSosId,
      sharingMode: sharingMode ?? this.sharingMode,
      geohazard: geohazard ?? this.geohazard,
      hasUnansweredPing: hasUnansweredPing ?? this.hasUnansweredPing,
    );
  }
}

enum EmergencyLogType { safeCheckIn, sosTriggered, sosResolved, familyPing, hazardAlert }

class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.createdAt,
    this.actorName,
    this.isPendingOffline = false,
  });

  final String id;
  final EmergencyLogType type;
  final String title;
  final String description;
  final DateTime createdAt;
  final String? actorName;
  final bool isPendingOffline;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'description': description,
        'created_at': createdAt.toIso8601String(),
        'actor_name': actorName,
        'is_pending_offline': isPendingOffline,
      };

  factory TimelineEntry.fromJson(Map<String, dynamic> json) {
    return TimelineEntry(
      id: json['id']?.toString() ?? '',
      type: EmergencyLogType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => EmergencyLogType.safeCheckIn,
      ),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      actorName: json['actor_name'] as String?,
      isPendingOffline: json['is_pending_offline'] == true,
    );
  }
}

/// Antrean mutasi offline (check-in / SOS / lokasi) dengan client_event_id untuk idempotensi (PRD FR-05.5 & FR-05.8).
class PendingOfflineMutation {
  const PendingOfflineMutation({
    required this.clientEventId,
    required this.kind, // checkin | sos | location
    required this.familyId,
    required this.createdAt,
    this.lat,
    this.lng,
    this.message,
    this.accuracyM,
    this.batteryPct,
  });

  final String clientEventId;
  final String kind;
  final String familyId;
  final DateTime createdAt;
  final double? lat;
  final double? lng;
  final String? message;
  final double? accuracyM;
  final int? batteryPct;

  Map<String, dynamic> toJson() => {
        'client_event_id': clientEventId,
        'kind': kind,
        'family_id': familyId,
        'created_at': createdAt.toIso8601String(),
        'lat': lat,
        'lng': lng,
        'message': message,
        'accuracy_m': accuracyM,
        'battery_pct': batteryPct,
      };

  factory PendingOfflineMutation.fromJson(Map<String, dynamic> json) {
    return PendingOfflineMutation(
      clientEventId: json['client_event_id'].toString(),
      kind: json['kind'].toString(),
      familyId: json['family_id'].toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      message: json['message'] as String?,
      accuracyM: (json['accuracy_m'] as num?)?.toDouble(),
      batteryPct: (json['battery_pct'] as num?)?.toInt(),
    );
  }
}
