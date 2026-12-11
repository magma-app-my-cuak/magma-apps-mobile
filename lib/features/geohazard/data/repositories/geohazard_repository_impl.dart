import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/geohazard_assessment.dart';
import '../../domain/repositories/geohazard_repository.dart';

class GeohazardRepositoryImpl implements GeohazardRepository {
  GeohazardRepositoryImpl({
    required Dio magmaPublicDio,
    required LocalCacheService localCache,
  })  : _dio = magmaPublicDio,
        _cache = localCache;

  final Dio _dio;
  final LocalCacheService _cache;

  static const _cacheKey = 'cuak_geohazard_cache';

  @override
  Future<Either<Failure, GeohazardAssessment>> checkLocation({
    required double lat,
    required double lng,
    bool forceRefresh = false,
  }) async {
    if (!GeoUtils.isWithinIndonesiaBounds(lat, lng)) {
      return const Left(
        ValidationFailure(
          'Koordinat berada di luar cakupan wilayah Indonesia (MAGMA PVMBG).',
        ),
      );
    }

    final coordKey = GeoUtils.coordinateCacheKey(lat, lng);
    final rawCache = _cache.readJson(_cacheKey);
    final cacheMap = rawCache is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawCache)
        : <String, dynamic>{};

    if (!forceRefresh && cacheMap[coordKey] is Map<String, dynamic>) {
      final cached = GeohazardAssessment.fromCacheJson(
        Map<String, dynamic>.from(cacheMap[coordKey] as Map),
      );
      final age = DateTime.now().difference(cached.checkedAt);
      if (age < AppConfig.geohazardCacheTtl) {
        return Right(cached);
      }
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.geohazardMyLocation,
        queryParameters: {'lat': lat, 'lng': lng},
      );

      final root = response.data;
      final data = root?['data'] is Map<String, dynamic>
          ? root!['data'] as Map<String, dynamic>
          : root;

      if (data == null) {
        return const Left(
          ServerFailure('Respons analisis geohazard MAGMA kosong.'),
        );
      }

      final assessment = _parseMagmaMyLocation(lat, lng, data);
      cacheMap[coordKey] = assessment.toJson();
      await _cache.writeJson(_cacheKey, cacheMap);
      return Right(assessment);
    } on DioException catch (e) {
      // Jika offline tapi masih ada cache lama, kembalikan dengan label cache (stale-while-revalidate).
      if (cacheMap[coordKey] is Map<String, dynamic>) {
        final stale = GeohazardAssessment.fromCacheJson(
          Map<String, dynamic>.from(cacheMap[coordKey] as Map),
        );
        return Right(stale);
      }
      return Left(mapExceptionToFailure(mapDioException(e)));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  GeohazardAssessment _parseMagmaMyLocation(
    double lat,
    double lng,
    Map<String, dynamic> data,
  ) {
    final volcano = data['volcano'] is Map ? data['volcano'] as Map : null;
    final advisory = data['volcano_advisory'] is Map
        ? data['volcano_advisory'] as Map
        : null;
    final ground = data['ground_movement'] is Map
        ? data['ground_movement'] as Map
        : null;
    final quake = data['earthquake'] is Map ? data['earthquake'] as Map : null;
    final tsunami = data['tsunami'] is Map ? data['tsunami'] as Map : null;

    return GeohazardAssessment(
      lat: lat,
      lng: lng,
      checkedAt: DateTime.now(),
      provinsi: data['provinsi']?.toString(),
      kabKota: data['kab_kota']?.toString(),
      volcanoKrbName: volcano?['namobj']?.toString(),
      volcanoKrbLevel: _toInt(volcano?['indga']),
      volcanoKrbRemark: volcano?['remark']?.toString(),
      volcanoAdvisoryName: advisory?['namobj']?.toString(),
      volcanoAdvisoryRemark: advisory?['remark']?.toString(),
      groundMovementLevel: ground?['unsur']?.toString(),
      groundMovementRemark:
          ground?['keterangan']?.toString() ?? ground?['zona']?.toString(),
      earthquakeClass: quake?['kelas']?.toString(),
      earthquakeMmi: quake?['namobj']?.toString(),
      tsunamiLevel: tsunami?['unsur']?.toString(),
      tsunamiArea: tsunami?['wilayah']?.toString(),
      isFromCache: false,
    );
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}

final geohazardRepositoryProvider = Provider<GeohazardRepository>((ref) {
  return GeohazardRepositoryImpl(
    magmaPublicDio: ref.watch(magmaPublicDioProvider),
    localCache: ref.watch(localCacheProvider),
  );
});
