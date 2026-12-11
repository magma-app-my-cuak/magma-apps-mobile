import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_provider.dart';
import '../../domain/entities/family_entities.dart';

/// RemoteDataSource sesuai 100% kontrak OpenAPI v0.2.0 `magma-apps-be`.
class BackendFamilyRemoteDataSource {
  BackendFamilyRemoteDataSource(this._dio);
  final Dio _dio;

  Future<List<FamilyGroup>> listFamilies() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiEndpoints.families);
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final list = payload['families'] as List<dynamic>? ?? [];
      return list.map((raw) {
        final m = raw as Map<String, dynamic>;
        final id = m['id'].toString();
        return FamilyGroup(
          id: id,
          name: m['name']?.toString() ?? 'Keluarga',
          role: m['role']?.toString() ?? 'member',
          inviteCode: 'CUAK-${id.substring(0, 4).toUpperCase()}',
        );
      }).toList();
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
        final m = raw as Map<String, dynamic>;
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

  Future<void> storeLocation({
    required String clientEventId,
    required double lat,
    required double lng,
    required double accuracyM,
    required DateTime recordedAt,
    int? batteryPct,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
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

final backendFamilyRemoteDataSourceProvider =
    Provider<BackendFamilyRemoteDataSource>((ref) {
  return BackendFamilyRemoteDataSource(ref.watch(backendDioProvider));
});
