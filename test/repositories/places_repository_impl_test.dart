import 'package:dio/dio.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/network/api_endpoints.dart';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:find_my_cuak/features/geohazard/domain/repositories/geohazard_repository.dart';
import 'package:find_my_cuak/features/preparedness/data/datasources/places_local_datasource.dart';
import 'package:find_my_cuak/features/preparedness/data/datasources/places_remote_datasource.dart';
import 'package:find_my_cuak/features/preparedness/data/repositories/places_repository_impl.dart';
import 'package:find_my_cuak/features/preparedness/domain/entities/important_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class _MockPlacesLocalDatasource extends Mock
    implements PlacesLocalDatasource {}

class _MockGeohazardRepository extends Mock implements GeohazardRepository {}

class _MockUuid extends Mock implements Uuid {}

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockPlacesLocalDatasource local;
  late _MockGeohazardRepository geohazard;
  late _MockUuid uuid;
  late PlacesRepositoryImpl repo;

  setUp(() {
    local = _MockPlacesLocalDatasource();
    geohazard = _MockGeohazardRepository();
    uuid = _MockUuid();
    when(() => uuid.v4()).thenReturn('place-new');
    when(() => local.savePlaces(any())).thenAnswer((_) async {});
    repo = PlacesRepositoryImpl(
      localDatasource: local,
      geohazardRepository: geohazard,
      uuid: uuid,
    );
  });

  test('PlaceCategory apiValue/fromApi supports all 8 OpenAPI v0.5.0 categories', () {
    const expected = {
      PlaceCategory.assemblyPoint: 'assembly_point',
      PlaceCategory.home: 'home',
      PlaceCategory.shelter: 'shelter',
      PlaceCategory.hospital: 'hospital',
      PlaceCategory.school: 'school',
      PlaceCategory.office: 'office',
      PlaceCategory.parentsHouse: 'parents_house',
      PlaceCategory.other: 'other',
    };

    expect(PlaceCategory.values.length, 8);
    for (final entry in expected.entries) {
      expect(entry.key.apiValue, entry.value);
      expect(PlaceCategory.fromApi(entry.value), entry.key);
    }
  });

  test('PlacesLocalDatasource returns empty list in live mode when cache is empty, and seed only when isDemoPreview is true', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final localDs = PlacesLocalDatasource(LocalCacheService(prefs));

    expect(localDs.loadPlaces(isDemoPreview: false), isEmpty);
    expect(localDs.loadPlaces(isDemoPreview: true), isNotEmpty);
  });

  test('PlacesRemoteDatasource & PlacesRepositoryImpl execute GET/POST/DELETE /api/v1/families/{id}/places', () async {
    final dio = _MockDio();
    final remoteDs = PlacesRemoteDatasource(dio);
    final remoteRepo = PlacesRepositoryImpl(
      localDatasource: local,
      geohazardRepository: geohazard,
      remoteDatasource: remoteDs,
      uuid: uuid,
    );
    final createdAt = DateTime.utc(2026, 12, 12, 7, 30);

    when(() => dio.get<Map<String, dynamic>>(ApiEndpoints.familyPlaces('fam-1')))
        .thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.familyPlaces('fam-1')),
        statusCode: 200,
        data: {
          'payload': {
            'places': [
              {
                'id': 'pl-1',
                'family_id': 'fam-1',
                'name': 'RSUD Sleman',
                'category': 'hospital',
                'address': 'Jl. Bhayangkara',
                'lat': -7.68,
                'lng': 110.34,
                'radius_m': 250.0,
                'created_by': 'u-1',
                'created_at': createdAt.toIso8601String(),
              },
            ],
          },
        },
      ),
    );

    final listRes = await remoteRepo.fetchRemotePlaces('fam-1');
    expect(listRes.isRight(), isTrue);
    final places = listRes.getOrElse((_) => []);
    expect(places.length, 1);
    expect(places.first.category, PlaceCategory.hospital);
    expect(places.first.radiusM, 250.0);
    expect(places.first.familyId, 'fam-1');

    when(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.familyPlaces('fam-1'),
        data: {
          'name': 'Barak Pengungsian',
          'category': 'shelter',
          'address': 'Pakem',
          'lat': -7.65,
          'lng': 110.42,
          'radius_m': 150.0,
        },
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.familyPlaces('fam-1')),
        statusCode: 201,
        data: {
          'payload': {
            'id': 'pl-2',
            'family_id': 'fam-1',
            'name': 'Barak Pengungsian',
            'category': 'shelter',
            'address': 'Pakem',
            'lat': -7.65,
            'lng': 110.42,
            'radius_m': 150.0,
            'created_by': 'u-1',
            'created_at': createdAt.toIso8601String(),
          },
        },
      ),
    );

    final createRes = await remoteRepo.createRemotePlace(
      familyId: 'fam-1',
      name: 'Barak Pengungsian',
      category: PlaceCategory.shelter,
      address: 'Pakem',
      lat: -7.65,
      lng: 110.42,
      radiusM: 150.0,
    );
    expect(createRes.isRight(), isTrue);
    expect(createRes.toOption().toNullable()?.id, 'pl-2');
    expect(createRes.toOption().toNullable()?.category, PlaceCategory.shelter);

    when(
      () => dio.delete<Map<String, dynamic>>(
        ApiEndpoints.familyPlace('fam-1', 'pl-2'),
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions:
            RequestOptions(path: ApiEndpoints.familyPlace('fam-1', 'pl-2')),
        statusCode: 200,
        data: {'payload': {'status': 'deleted'}},
      ),
    );

    final deleteRes = await remoteRepo.deleteRemotePlace(
      familyId: 'fam-1',
      placeId: 'pl-2',
    );
    expect(deleteRes.isRight(), isTrue);
  });

  test('addAndValidatePlace marks verifiedSafe and clears previous assembly point', () async {
    const existingAssembly = ImportantPlace(
      id: 'p-old',
      category: PlaceCategory.assemblyPoint,
      label: 'Old Assembly',
      address: 'Sleman',
      lat: -7.72,
      lng: 110.35,
      isAssemblyPoint: true,
    );
    final safeAssessment = GeohazardAssessment(
      lat: -7.73,
      lng: 110.36,
      checkedAt: DateTime(2026, 12, 12),
      provinsi: 'DI Yogyakarta',
      kabKota: 'Kabupaten Sleman',
      groundMovementLevel: 'Rendah',
    );

    when(
      () => geohazard.checkLocation(
        lat: -7.73,
        lng: 110.36,
        forceRefresh: true,
      ),
    ).thenAnswer((_) async => Right(safeAssessment));

    final added = await repo.addAndValidatePlace(
      category: PlaceCategory.assemblyPoint,
      label: 'Lapangan Baru',
      address: '',
      lat: -7.73,
      lng: 110.36,
      isAssemblyPoint: true,
      currentPlaces: const [existingAssembly],
    );

    expect(added.validationStatus, PlaceValidationStatus.verifiedSafe);
    expect(added.isAssemblyPoint, isTrue);
    expect(added.address, 'Kabupaten Sleman, DI Yogyakarta');
    // Persistence is delegated to PlacesController after its _authEpoch guard.
    verifyNever(() => local.savePlaces(any()));
  });

  test('addAndValidatePlace marks inHazardZone when volcano KRB detected', () async {
    final dangerAssessment = GeohazardAssessment(
      lat: -7.59,
      lng: 110.42,
      checkedAt: DateTime(2026, 12, 12),
      volcanoKrbName: 'Gunung Merapi',
      volcanoKrbLevel: 3,
    );
    when(
      () => geohazard.checkLocation(
        lat: -7.59,
        lng: 110.42,
        forceRefresh: true,
      ),
    ).thenAnswer((_) async => Right(dangerAssessment));

    final added = await repo.addAndValidatePlace(
      category: PlaceCategory.home,
      label: 'Pos Kaliurang',
      address: 'Kaliurang',
      lat: -7.59,
      lng: 110.42,
      isAssemblyPoint: false,
      currentPlaces: const [],
    );
    expect(added.validationStatus, PlaceValidationStatus.inHazardZone);
  });

  test('addAndValidatePlace marks unchecked on geohazard failure', () async {
    when(
      () => geohazard.checkLocation(
        lat: -7.7,
        lng: 110.3,
        forceRefresh: true,
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));

    final added = await repo.addAndValidatePlace(
      category: PlaceCategory.office,
      label: 'Kantor',
      address: '',
      lat: -7.7,
      lng: 110.3,
      isAssemblyPoint: false,
      currentPlaces: const [],
    );
    expect(added.validationStatus, PlaceValidationStatus.unchecked);
    expect(added.address, '-7.7000, 110.3000');
  });

  test('revalidatePlace returns updated ImportantPlace or null on failure', () async {
    const place = ImportantPlace(
      id: 'p1',
      category: PlaceCategory.home,
      label: 'Rumah',
      address: 'Sleman',
      lat: -7.71,
      lng: 110.35,
    );
    final safe = GeohazardAssessment(
      lat: -7.71,
      lng: 110.35,
      checkedAt: DateTime(2026, 12, 12),
      groundMovementLevel: 'Rendah',
    );
    when(
      () => geohazard.checkLocation(
        lat: -7.71,
        lng: 110.35,
        forceRefresh: true,
      ),
    ).thenAnswer((_) async => Right(safe));

    final updated = await repo.revalidatePlace(place);
    expect(updated?.validationStatus, PlaceValidationStatus.verifiedSafe);

    when(
      () => geohazard.checkLocation(
        lat: -7.71,
        lng: 110.35,
        forceRefresh: true,
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    expect(await repo.revalidatePlace(place), isNull);
  });
}
