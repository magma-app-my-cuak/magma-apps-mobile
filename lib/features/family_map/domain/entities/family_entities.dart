import '../../../../core/utils/geo_utils.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';

enum LocationSharingMode {
  always,
  emergencyOnly,
  paused;

  String get apiValue => switch (this) {
        LocationSharingMode.always => 'always',
        LocationSharingMode.emergencyOnly => 'emergency_only',
        LocationSharingMode.paused => 'paused',
      };

  static LocationSharingMode fromApi(String? raw) {
    switch (raw?.trim()) {
      case 'emergency_only':
      case 'emergencyOnly':
        return LocationSharingMode.emergencyOnly;
      case 'paused':
        return LocationSharingMode.paused;
      case 'always':
      default:
        return LocationSharingMode.always;
    }
  }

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
    this.memberCount = 1,
  });

  final String id;
  final String name;
  final String role; // coordinator | member
  final String inviteCode;
  final DateTime? inviteExpiresAt;
  final int memberCount;

  bool get isCoordinator => role == 'coordinator';

  FamilyGroup copyWith({
    String? id,
    String? name,
    String? role,
    String? inviteCode,
    DateTime? inviteExpiresAt,
    int? memberCount,
  }) {
    return FamilyGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      inviteCode: inviteCode ?? this.inviteCode,
      inviteExpiresAt: inviteExpiresAt ?? this.inviteExpiresAt,
      memberCount: memberCount ?? this.memberCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
        'invite_code': inviteCode,
        'invite_expires_at': inviteExpiresAt?.toIso8601String(),
        'member_count': memberCount,
      };

  factory FamilyGroup.fromJson(Map<String, dynamic> json) {
    return FamilyGroup(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Keluarga',
      role: json['role']?.toString() ?? 'member',
      inviteCode: json['invite_code']?.toString() ?? '',
      inviteExpiresAt: json['invite_expires_at'] != null
          ? DateTime.tryParse(json['invite_expires_at'].toString())
          : null,
      memberCount: (json['member_count'] as num?)?.toInt() ?? 1,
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
    this.joinedAt,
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
  final DateTime? joinedAt;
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
    DateTime? joinedAt,
    int? batteryPct,
    String? locationLabel,
    String? latestMessage,
    String? phone,
    String? activeSosId,
    bool clearActiveSosId = false,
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
      joinedAt: joinedAt ?? this.joinedAt,
      batteryPct: batteryPct ?? this.batteryPct,
      locationLabel: locationLabel ?? this.locationLabel,
      latestMessage: latestMessage ?? this.latestMessage,
      phone: phone ?? this.phone,
      activeSosId:
          clearActiveSosId ? null : (activeSosId ?? this.activeSosId),
      sharingMode: sharingMode ?? this.sharingMode,
      geohazard: geohazard ?? this.geohazard,
      hasUnansweredPing: hasUnansweredPing ?? this.hasUnansweredPing,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'display_name': displayName,
        'role': role,
        'sos_active': sosActive,
        'safety_status': safetyStatus,
        'location_freshness': locationFreshness,
        'lat': lat,
        'lng': lng,
        'recorded_at': recordedAt?.toIso8601String(),
        'check_in_at': checkInAt?.toIso8601String(),
        'joined_at': joinedAt?.toIso8601String(),
        'battery_pct': batteryPct,
        'location_label': locationLabel,
        'latest_message': latestMessage,
        'phone': phone,
        'active_sos_id': activeSosId,
        'sharing_mode': sharingMode.apiValue,
        'geohazard': geohazard?.toJson(),
        'has_unanswered_ping': hasUnansweredPing,
      };

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    final rawGeo = json['geohazard'];
    return FamilyMember(
      userId: json['user_id']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? 'Anggota',
      role: json['role']?.toString() ?? 'member',
      sosActive: json['sos_active'] == true,
      safetyStatus: json['safety_status']?.toString() ?? 'unconfirmed',
      locationFreshness: json['location_freshness']?.toString() ?? 'unknown',
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      recordedAt: json['recorded_at'] != null
          ? DateTime.tryParse(json['recorded_at'].toString())
          : null,
      checkInAt: json['check_in_at'] != null
          ? DateTime.tryParse(json['check_in_at'].toString())
          : null,
      joinedAt: json['joined_at'] != null
          ? DateTime.tryParse(json['joined_at'].toString())
          : null,
      batteryPct: (json['battery_pct'] as num?)?.toInt(),
      locationLabel: json['location_label']?.toString(),
      latestMessage: json['latest_message']?.toString(),
      phone: json['phone']?.toString(),
      activeSosId: json['active_sos_id']?.toString(),
      sharingMode: LocationSharingMode.fromApi(
        json['sharing_mode']?.toString(),
      ),
      geohazard: rawGeo is Map
          ? GeohazardAssessment.fromCacheJson(Map<String, dynamic>.from(rawGeo))
          : null,
      hasUnansweredPing: json['has_unanswered_ping'] == true,
    );
  }
}

class FamilyDetail {
  const FamilyDetail({
    required this.group,
    required this.members,
  });

  final FamilyGroup group;
  final List<FamilyMember> members;
}

class InviteRotationResult {
  const InviteRotationResult({
    required this.inviteCode,
    required this.inviteExpiresAt,
  });

  final String inviteCode;
  final DateTime inviteExpiresAt;
}

class LocationStoreResult {
  const LocationStoreResult({
    required this.clientEventId,
    required this.status,
    this.reason,
  });

  final String clientEventId;
  final String status; // accepted | duplicate | rejected
  final String? reason;

  bool get isFlushed => status == 'accepted' || status == 'duplicate';
  bool get isRejected => status == 'rejected';
}

class StoreLocationsOutcome {
  const StoreLocationsOutcome({required this.results});

  final List<LocationStoreResult> results;

  bool get allRejected =>
      results.isNotEmpty && results.every((r) => r.isRejected);
  bool get hasAcceptedOrDuplicate => results.any((r) => r.isFlushed);
}

enum EmergencyLogType {
  safeCheckIn,
  sosTriggered,
  sosResolved,
  familyPing,
  hazardAlert,
  placeAdded;

  static EmergencyLogType fromApi(String? raw) {
    switch (raw?.trim()) {
      case 'sos':
      case 'sosTriggered':
        return EmergencyLogType.sosTriggered;
      case 'sos_resolved':
      case 'sosResolved':
        return EmergencyLogType.sosResolved;
      case 'checkin':
      case 'safeCheckIn':
        return EmergencyLogType.safeCheckIn;
      case 'ping':
      case 'familyPing':
        return EmergencyLogType.familyPing;
      case 'place_added':
      case 'placeAdded':
        return EmergencyLogType.placeAdded;
      case 'hazard':
      case 'hazard_alert':
      case 'hazardAlert':
        return EmergencyLogType.hazardAlert;
      default:
        return EmergencyLogType.safeCheckIn;
    }
  }
}

class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.createdAt,
    this.actorUserId,
    this.actorName,
    this.metadata,
    this.isPendingOffline = false,
  });

  final String id;
  final EmergencyLogType type;
  final String title;
  final String description;
  final DateTime createdAt;
  final String? actorUserId;
  final String? actorName;
  final Map<String, dynamic>? metadata;
  final bool isPendingOffline;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'description': description,
        'created_at': createdAt.toIso8601String(),
        'actor_user_id': actorUserId,
        'actor_name': actorName,
        'metadata': metadata,
        'is_pending_offline': isPendingOffline,
      };

  factory TimelineEntry.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    return TimelineEntry(
      id: json['id']?.toString() ?? '',
      type: EmergencyLogType.fromApi(json['type']?.toString()),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      actorUserId: json['actor_user_id']?.toString(),
      actorName: json['actor_name']?.toString(),
      metadata: rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : null,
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
      clientEventId: json['client_event_id']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      familyId: json['family_id']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      lat: _parseDouble(json['lat']),
      lng: _parseDouble(json['lng']),
      message: json['message']?.toString(),
      accuracyM: _parseDouble(json['accuracy_m']),
      batteryPct: _parseInt(json['battery_pct']),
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
