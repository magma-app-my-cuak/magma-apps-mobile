import 'package:dio/dio.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../domain/entities/family_entities.dart';

/// RemoteDataSource sesuai 100% kontrak OpenAPI v0.5.0 `magma-apps-be`.
class BackendFamilyDatasource {
  BackendFamilyDatasource(this._dio);
  final Dio _dio;

  Future<List<FamilyGroup>> listFamilies() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiEndpoints.families);
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final list = payload['families'] as List<dynamic>? ?? [];
      return list.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return FamilyGroup(
          id: m['id'].toString(),
          name: m['name']?.toString() ?? 'Keluarga',
          role: m['role']?.toString() ?? 'member',
          inviteCode: m['invite_code']?.toString() ?? '',
          inviteExpiresAt: m['invite_expires_at'] != null
              ? DateTime.tryParse(m['invite_expires_at'].toString())
              : null,
          memberCount: (m['member_count'] as num?)?.toInt() ?? 1,
        );
      }).toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<FamilyGroup> createFamily(String name) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.families,
        data: {'name': name.trim()},
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return FamilyGroup(
        id: payload['id'].toString(),
        name: payload['name']?.toString() ?? name.trim(),
        role: payload['role']?.toString() ?? 'coordinator',
        inviteCode: payload['invite_code']?.toString() ?? '',
        inviteExpiresAt: payload['invite_expires_at'] != null
            ? DateTime.tryParse(payload['invite_expires_at'].toString())
            : null,
        memberCount: 1,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<FamilyGroup> joinFamily(String inviteCode) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familiesJoin,
        data: {'invite_code': inviteCode.trim().toUpperCase()},
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return FamilyGroup(
        id: payload['id'].toString(),
        name: payload['name']?.toString() ?? 'Keluarga',
        role: payload['role']?.toString() ?? 'member',
        inviteCode: inviteCode.trim().toUpperCase(),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<FamilyDetail> getFamilyDetail(String familyId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.familyDetail(familyId),
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final rawMembers = payload['members'] as List<dynamic>? ?? [];
      final members = rawMembers.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return FamilyMember(
          userId: m['user_id']?.toString() ?? '',
          displayName: m['display_name']?.toString() ?? 'Anggota',
          role: m['role']?.toString() ?? 'member',
          sosActive: false,
          safetyStatus: 'unconfirmed',
          locationFreshness: 'unknown',
          sharingMode: LocationSharingMode.fromApi(
            m['sharing_mode']?.toString(),
          ),
          joinedAt: m['joined_at'] != null
              ? DateTime.tryParse(m['joined_at'].toString())
              : null,
        );
      }).toList();

      return FamilyDetail(
        group: FamilyGroup(
          id: payload['id']?.toString() ?? familyId,
          name: payload['name']?.toString() ?? 'Keluarga',
          role: 'member',
          inviteCode: payload['invite_code']?.toString() ?? '',
          inviteExpiresAt: payload['invite_expires_at'] != null
              ? DateTime.tryParse(payload['invite_expires_at'].toString())
              : null,
          memberCount: members.length,
        ),
        members: members,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<InviteRotationResult> rotateInviteCode(String familyId) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familyInviteRotate(familyId),
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return InviteRotationResult(
        inviteCode: payload['invite_code']?.toString() ?? '',
        inviteExpiresAt: DateTime.tryParse(
              payload['invite_expires_at']?.toString() ?? '',
            ) ??
            DateTime.now().add(const Duration(hours: 24)),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<String> updateMemberRole({
    required String familyId,
    required String userId,
    required String role,
  }) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiEndpoints.familyMember(familyId, userId),
        data: {'role': role},
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return payload['role']?.toString() ?? role;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<void> removeOrLeaveMember({
    required String familyId,
    required String userId,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        ApiEndpoints.familyMember(familyId, userId),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<List<FamilyMember>> getFamilyMap(
    String familyId, {
    String? contextId,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.familyMap(familyId),
        queryParameters:
            contextId != null ? {'context_id': contextId} : null,
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final list = payload['members'] as List<dynamic>? ?? [];
      return list.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return FamilyMember(
          userId: m['user_id'].toString(),
          displayName: m['display_name']?.toString() ?? 'Anggota',
          role: m['role']?.toString() ?? 'member',
          lat: (m['lat'] as num?)?.toDouble(),
          lng: (m['lng'] as num?)?.toDouble(),
          recordedAt: m['recorded_at'] != null
              ? DateTime.tryParse(m['recorded_at'].toString())
              : null,
          checkInAt: m['check_in_at'] != null
              ? DateTime.tryParse(m['check_in_at'].toString())
              : null,
          sosActive: m['sos_active'] == true,
          safetyStatus: m['safety_status']?.toString() ?? 'unconfirmed',
          locationFreshness: m['location_freshness']?.toString() ?? 'unknown',
        );
      }).toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<TimelineEntry> sendFamilyPing({
    required String familyId,
    String? targetUserId,
    String? message,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familyPings(familyId),
        data: {
          if (targetUserId != null && targetUserId.isNotEmpty)
            'target_user_id': targetUserId,
          if (message != null && message.trim().isNotEmpty)
            'message': message.trim(),
        },
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final createdAt = DateTime.tryParse(
            payload['created_at']?.toString() ?? '',
          ) ??
          DateTime.now();
      final msg = payload['message']?.toString();
      return TimelineEntry(
        id: payload['id']?.toString() ?? '',
        type: EmergencyLogType.familyPing,
        title: 'Ping Keluarga terkirim',
        description: (msg != null && msg.isNotEmpty)
            ? msg
            : 'Permintaan konfirmasi keselamatan dikirim ke anggota keluarga.',
        createdAt: createdAt,
        actorUserId: payload['sender_id']?.toString(),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<List<TimelineEntry>> getFamilyTimeline(
    String familyId, {
    int limit = 50,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.familyTimeline(familyId),
        queryParameters: {'limit': limit},
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final list = payload['events'] as List<dynamic>? ?? [];
      return list.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        final type = EmergencyLogType.fromApi(m['type']?.toString());
        final actorName = m['actor_name']?.toString() ?? 'Anggota';
        final summary = m['summary']?.toString() ?? '';
        final rawMeta = m['metadata'];
        return TimelineEntry(
          id: m['id']?.toString() ?? '',
          type: type,
          title: _timelineTitle(type, actorName),
          description: summary,
          createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
              DateTime.now(),
          actorUserId: m['actor_user_id']?.toString(),
          actorName: actorName,
          metadata:
              rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : null,
        );
      }).toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  String _timelineTitle(EmergencyLogType type, String actorName) {
    return switch (type) {
      EmergencyLogType.sosTriggered => '🚨 SOS AKTIF — $actorName',
      EmergencyLogType.sosResolved => 'SOS Selesai — $actorName',
      EmergencyLogType.safeCheckIn => '$actorName mengonfirmasi "SAYA AMAN"',
      EmergencyLogType.familyPing => '$actorName mengirim Ping Keluarga',
      EmergencyLogType.placeAdded => '$actorName menambah Lokasi Penting',
      EmergencyLogType.hazardAlert => 'Peringatan Bahaya — $actorName',
    };
  }

  Future<StoreLocationsOutcome> storeLocation({
    required String clientEventId,
    required double lat,
    required double lng,
    required double accuracyM,
    required DateTime recordedAt,
    int? batteryPct,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.locations,
        data: {
          'client_event_id': clientEventId,
          'lat': lat,
          'lng': lng,
          'accuracy_m': accuracyM,
          if (batteryPct != null) 'battery_pct': batteryPct,
          'recorded_at': recordedAt.toUtc().toIso8601String(),
        },
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final rawResults = payload['results'] as List<dynamic>? ?? [];
      final results = rawResults.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return LocationStoreResult(
          clientEventId: m['client_event_id']?.toString() ?? clientEventId,
          status: m['status']?.toString() ?? 'accepted',
          reason: m['reason']?.toString(),
        );
      }).toList();
      return StoreLocationsOutcome(results: results);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<String> sendSafeCheckIn({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
    String? message,
    String? contextId,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familyCheckIn(familyId),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        data: {
          if (lat != null && lng != null) ...{'lat': lat, 'lng': lng},
          if (message != null && message.trim().isNotEmpty)
            'message': message.trim(),
          if (contextId != null) 'context_id': contextId,
        },
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return payload['id']?.toString() ?? idempotencyKey;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<String> startSos({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familySos(familyId),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        data: {
          if (lat != null && lng != null) ...{'lat': lat, 'lng': lng},
        },
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return payload['id']?.toString() ?? idempotencyKey;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<void> resolveSos({
    required String sosId,
    required String idempotencyKey,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.resolveSos(sosId),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
