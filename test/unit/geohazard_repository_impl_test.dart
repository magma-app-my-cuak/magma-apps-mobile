import 'package:dio/dio.dart';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/features/geohazard/data/repositories/geohazard_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio magmaDio;
  late _MockDio reverseDio;
  late LocalCacheService cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    cache = LocalCacheService(prefs);
    magmaDio = _MockDio();
    reverseDio = _MockDio();
  });

  test('mengutamakan alamat reverse geocoding akurat saat kab_kota VSI meleset',
      () async {
    when(
      () => magmaDio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/public/geohazard/my-location'),
        statusCode: 200,
        data: {
          'success': true,
          'data': {
            'provinsi': 'JAWA TIMUR',
            'kab_kota': 'SAMPANG',
            'ground_movement': {'unsur': 'Rendah', 'keterangan': 'Aman'},
            'earthquake': {'kelas': 'Menengah', 'namobj': 'VII-VIII MMI'},
          },
        },
      ),
    );

    when(
      () => reverseDio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/reverse'),
        statusCode: 200,
        data: {
          'address': {
            'suburb': 'Ketawanggede',
            'district': 'Lowokwaru',
            'city': 'Kota Malang',
            'state': 'Jawa Timur',
          },
        },
      ),
    );

    final repo = GeohazardRepositoryImpl(
      magmaPublicDio: magmaDio,
      localCache: cache,
      reverseGeocodeDio: reverseDio,
    );

    final result = await repo.checkLocation(lat: -7.9524, lng: 112.6138);
    expect(result.isRight(), isTrue);
    final assessment = result.getOrElse((_) => throw StateError('unexpected'));
    expect(assessment.areaLabel, 'Lowokwaru, Kota Malang, Jawa Timur');
    expect(assessment.groundMovementLevel, 'Rendah');
    expect(assessment.earthquakeClass, 'Menengah');
  });

  test('fallback ke kab_kota VSI saat reverse geocoding gagal/offline',
      () async {
    when(
      () => magmaDio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/public/geohazard/my-location'),
        statusCode: 200,
        data: {
          'success': true,
          'data': {
            'provinsi': 'DAERAH ISTIMEWA YOGYAKARTA',
            'kab_kota': 'KOTA YOGYAKARTA',
            'ground_movement': {'unsur': 'Sangat Rendah'},
          },
        },
      ),
    );

    when(
      () => reverseDio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/reverse'),
        type: DioExceptionType.connectionTimeout,
      ),
    );

    final repo = GeohazardRepositoryImpl(
      magmaPublicDio: magmaDio,
      localCache: cache,
      reverseGeocodeDio: reverseDio,
    );

    final result = await repo.checkLocation(lat: -7.7829, lng: 110.3670);
    expect(result.isRight(), isTrue);
    final assessment = result.getOrElse((_) => throw StateError('unexpected'));
    expect(assessment.areaLabel, 'KOTA YOGYAKARTA, DAERAH ISTIMEWA YOGYAKARTA');
  });
}
