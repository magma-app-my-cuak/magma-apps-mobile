import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/geohazard_assessment.dart';
import '../../domain/repositories/geohazard_repository.dart';

class GeohazardRepositoryImpl implements GeohazardRepository {
  GeohazardRepositoryImpl({
    required Dio magmaPublicDio,
    required LocalCacheService localCache,
    Dio? reverseGeocodeDio,
  })  : _dio = magmaPublicDio,
        _cache = localCache,
        _reverseGeocodeDio = reverseGeocodeDio ??
            Dio(
              BaseOptions(
                baseUrl: 'https://nominatim.openstreetmap.org',
                connectTimeout: const Duration(seconds: 4),
                receiveTimeout: const Duration(seconds: 4),
                headers: const {
                  'Accept': 'application/json',
                  'User-Agent': 'FindMyCUAK/1.0 (https://dolpin-fourthree.bccdev.id)',
                },
              ),
            );

  final Dio _dio;
  final LocalCacheService _cache;
  final Dio _reverseGeocodeDio;

  // v2 membatalkan cache lama dari API VSI yang polygon kab_kota-nya sempat meleset.
  static const _cacheKey = 'cuak_geohazard_cache_v2';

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

    if (!forceRefresh && cacheMap[coordKey] is Map) {
      try {
        final cached = GeohazardAssessment.fromCacheJson(
          Map<String, dynamic>.from(cacheMap[coordKey] as Map),
        );
        final age = DateTime.now().difference(cached.checkedAt);
        if (age < AppConfig.geohazardCacheTtl) {
          return Right(cached);
        }
      } catch (_) {
        // Abaikan cache korup dan ambil ulang dari server.
      }
    }

    try {
      final magmaFuture = _dio.get<Map<String, dynamic>>(
        ApiEndpoints.geohazardMyLocation,
        queryParameters: {'lat': lat, 'lng': lng},
      );
      final reverseFuture = _reverseGeocode(lat: lat, lng: lng);

      final response = await magmaFuture;
      final accurateRegion = await reverseFuture;

      final root = response.data;
      final data = root?['data'] is Map<String, dynamic>
          ? root!['data'] as Map<String, dynamic>
          : root;

      if (data == null) {
        return const Left(
          ServerFailure('Respons analisis geohazard MAGMA kosong.'),
        );
      }

      final assessment = _parseMagmaMyLocation(
        lat,
        lng,
        data,
        accurateKabKota: accurateRegion?.kabKota,
        accurateProvinsi: accurateRegion?.provinsi,
      );
      cacheMap[coordKey] = assessment.toJson();
      await _cache.writeJson(_cacheKey, cacheMap);
      return Right(assessment);
    } on DioException catch (e) {
      // Jika offline tapi masih ada cache lama, kembalikan dengan label cache (stale-while-revalidate).
      if (cacheMap[coordKey] is Map) {
        try {
          final stale = GeohazardAssessment.fromCacheJson(
            Map<String, dynamic>.from(cacheMap[coordKey] as Map),
          );
          return Right(stale);
        } catch (_) {
          // Abaikan cache korup.
        }
      }
      return Left(mapExceptionToFailure(mapDioException(e)));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  /// Reverse geocoding akurat lewat OpenStreetMap Nominatim karena polygon
  /// `kab_kota` pada endpoint VSI ESDM kadang bergeser antar-kabupaten.
  Future<({String? kabKota, String? provinsi})?> _reverseGeocode({
    required double lat,
    required double lng,
  }) async {
    try {
      final res = await _reverseGeocodeDio.get<Map<String, dynamic>>(
        '/reverse',
        queryParameters: {
          'format': 'jsonv2',
          'lat': lat,
          'lon': lng,
          'zoom': 14,
          'accept-language': 'id',
        },
      );
      final address = res.data?['address'];
      if (address is! Map) return null;

      String? pickFirst(List<String> keys) {
        for (final key in keys) {
          final raw = address[key]?.toString().trim();
          if (raw != null && raw.isNotEmpty) return raw;
        }
        return null;
      }

      final subArea = pickFirst([
        'city_district',
        'district',
        'suburb',
        'village',
        'town',
      ]);
      final cityOrRegency = pickFirst([
        'city',
        'county',
        'municipality',
        'regency',
      ]);
      final province = pickFirst(['state', 'region']);

      String? kabKota;
      if (subArea != null &&
          cityOrRegency != null &&
          subArea.toLowerCase() != cityOrRegency.toLowerCase()) {
        kabKota = '$subArea, $cityOrRegency';
      } else {
        kabKota = cityOrRegency ?? subArea;
      }

      if (kabKota == null && province == null) return null;
      return (kabKota: kabKota, provinsi: province);
    } catch (_) {
      // Best-effort: bila Nominatim gagal/timeout, jatuh kembali ke data VSI.
      return null;
    }
  }

  GeohazardAssessment _parseMagmaMyLocation(
    double lat,
    double lng,
    Map<String, dynamic> data, {
    String? accurateKabKota,
    String? accurateProvinsi,
  }) {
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
      provinsi: accurateProvinsi ?? data['provinsi']?.toString(),
      kabKota: accurateKabKota ?? data['kab_kota']?.toString(),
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
