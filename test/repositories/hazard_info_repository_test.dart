import 'package:dio/dio.dart';
import 'package:find_my_cuak/core/network/api_endpoints.dart';
import 'package:find_my_cuak/features/hazard_info/data/repositories/hazard_info_repository.dart';
import 'package:find_my_cuak/features/hazard_info/domain/entities/hazard_entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio backendDio;
  late _MockDio proxyDio;

  setUp(() {
    backendDio = _MockDio();
    proxyDio = _MockDio();
  });

  Response<Map<String, dynamic>> okMapResponse(
    String path,
    Map<String, dynamic> data,
  ) {
    return Response<Map<String, dynamic>>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: data,
    );
  }

  test('fetchHazards uses live backend when available and preserves simulation/stale flags', () async {
    final repo = HazardInfoRepository(backendDio: backendDio, proxyDio: proxyDio);

    when(() => backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsVolcanoes))
        .thenAnswer(
      (_) async => okMapResponse(ApiEndpoints.hazardsVolcanoes, {
        'payload': {
          'data_mode': 'simulation',
          'stale': true,
          'fetched_at': '2026-12-12T05:00:00Z',
          'items': [
            {
              'id': 'MER',
              'title': 'Gunung Merapi',
              'lat': -7.5407,
              'lng': 110.4457,
              'level': 3,
            },
          ],
        },
      }),
    );
    when(() => backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsEarthquakes))
        .thenAnswer(
      (_) async => okMapResponse(ApiEndpoints.hazardsEarthquakes, {
        'payload': {
          'data_mode': 'live',
          'stale': false,
          'items': [
            {
              'id': 'eq1',
              'title': 'Gempa Bantul',
              'lat': -8.1,
              'lng': 110.2,
              'magnitude': 5.1,
              'tsunami': false,
            },
          ],
        },
      }),
    );
    when(() => backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsGroundMovements))
        .thenAnswer(
      (_) async => okMapResponse(ApiEndpoints.hazardsGroundMovements, {
        'payload': {
          'data_mode': 'live',
          'stale': false,
          'items': [],
        },
      }),
    );

    final snapshot = await repo.fetchHazards(useLiveBackend: true);
    expect(snapshot.sourceMode, HazardSourceMode.backendSimulation);
    expect(snapshot.isStale, isTrue);
    expect(snapshot.volcanoes.single.name, 'Gunung Merapi');
    expect(snapshot.earthquakes.single.magnitude, 5.1);
  });

  test('fetchHazards falls back to magmaProxy when backend fails or disabled', () async {
    final repo = HazardInfoRepository(backendDio: backendDio, proxyDio: proxyDio);
    when(() => backendDio.get<Map<String, dynamic>>(any()))
        .thenThrow(DioException(requestOptions: RequestOptions(path: '/')));
    when(() => proxyDio.get<dynamic>(ApiEndpoints.proxyVolcanoList)).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: ApiEndpoints.proxyVolcanoList),
        statusCode: 200,
        data: [
          {
            'ga_code': 'SMR',
            'ga_nama_gapi': 'Gunung Semeru',
            'ga_prov_gapi': 'Jawa Timur',
            'ga_kab_gapi': 'Lumajang',
            'ga_lat_gapi': -8.108,
            'ga_lon_gapi': 112.922,
            'ga_status': 3,
          },
        ],
      ),
    );
    when(() => proxyDio.get<dynamic>(ApiEndpoints.proxyEarthquakeList))
        .thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: ApiEndpoints.proxyEarthquakeList),
        statusCode: 200,
        data: [],
      ),
    );

    final snapshot = await repo.fetchHazards(useLiveBackend: true);
    expect(snapshot.sourceMode, HazardSourceMode.magmaProxy);
    expect(snapshot.volcanoes.single.code, 'SMR');
  });

  test('fetchHazards falls back to localReference when offline/preview', () async {
    final repo = HazardInfoRepository(backendDio: backendDio);
    final snapshot = await repo.fetchHazards(useLiveBackend: false);
    expect(snapshot.sourceMode, HazardSourceMode.localReference);
    expect(snapshot.volcanoes, isNotEmpty);
    expect(snapshot.earthquakes, isNotEmpty);
    expect(snapshot.groundMovements, isNotEmpty);
  });
}
