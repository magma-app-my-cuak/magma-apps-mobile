import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/location/location_gateway.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/core/notifications/notification_gateway.dart';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/features/auth/domain/entities/auth_session.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/auth/presentation/providers/auth_provider.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/family_map/presentation/providers/family_workspace_controller.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:find_my_cuak/features/geohazard/domain/repositories/geohazard_repository.dart';
import 'package:find_my_cuak/features/preparedness/data/datasources/places_local_datasource.dart';
import 'package:find_my_cuak/features/preparedness/data/repositories/places_repository_impl.dart';
import 'package:find_my_cuak/features/preparedness/domain/entities/important_place.dart';
import 'package:find_my_cuak/features/preparedness/domain/repositories/places_repository.dart';
import 'package:find_my_cuak/features/preparedness/presentation/providers/places_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class _MockPlacesRepository extends Mock implements PlacesRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockGeohazardRepository extends Mock implements GeohazardRepository {}

class _MockLocationGateway extends Mock implements LocationGateway {}

class _MockUuid extends Mock implements Uuid {}

class _FakeConnectivityGateway implements ConnectivityGateway {
  final _ctrl = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;

  @override
  Future<bool> checkOnline() async => true;

  Future<void> dispose() => _ctrl.close();
}

class _FakeNotificationGateway implements NotificationGateway {
  @override
  String? get fcmToken => null;

  @override
  String get platformName => 'android';

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Stream<NotificationTapPayload> get onNotificationTap => const Stream.empty();

  @override
  Future<NotificationTapPayload?> getInitialTap() async => null;

  @override
  Future<String?> refreshFcmToken() async => null;

  @override
  Future<void> showHazardAlertNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {}

  @override
  Future<void> showInfoNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {}

  @override
  Future<void> showSosNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {}
}

_MockFamilyRepository _createStubbedFamilyRepo({
  List<FamilyGroup> groups = const [],
}) {
  final familyRepo = _MockFamilyRepository();
  when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
      .thenReturn(groups);
  when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
      .thenReturn(const []);
  when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
      .thenReturn(const []);
  when(() => familyRepo.loadSharingMode())
      .thenReturn(LocationSharingMode.always);
  when(() => familyRepo.loadPendingQueue()).thenReturn(const []);
  when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
  when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
  when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
  when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
  when(() => familyRepo.listFamilies()).thenAnswer((_) async => Right(groups));
  if (groups.isNotEmpty) {
    for (final g in groups) {
      when(() => familyRepo.getFamilyMap(g.id))
          .thenAnswer((_) async => const Right([]));
      when(() => familyRepo.getFamilyDetail(g.id)).thenAnswer(
        (_) async => Right(FamilyDetail(group: g, members: const [])),
      );
      when(() => familyRepo.getFamilyTimeline(g.id))
          .thenAnswer((_) async => const Right([]));
    }
  }
  return familyRepo;
}

void main() {
  setUpAll(() {
    registerFallbackValue(PlaceCategory.assemblyPoint);
    registerFallbackValue(
      const ImportantPlace(
        id: 'fb',
        category: PlaceCategory.home,
        label: 'fb',
        address: 'fb',
        lat: -7.7,
        lng: 110.3,
      ),
    );
  });

  test('PlacesController loads initial places, adds place, tracks primaryAssemblyPoint, and revalidates', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const initialHome = ImportantPlace(
      id: 'p1',
      category: PlaceCategory.home,
      label: 'Rumah',
      address: 'Sleman',
      lat: -7.71,
      lng: 110.35,
      isAssemblyPoint: true,
      validationStatus: PlaceValidationStatus.unchecked,
    );
    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([initialHome]);
    when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
    final familyRepo = _createStubbedFamilyRepo();
    final connectivity = _FakeConnectivityGateway();

    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    final state0 = container.read(placesControllerProvider);
    expect(state0.places.length, 1);
    expect(state0.primaryAssemblyPoint?.id, 'p1');

    const newAssembly = ImportantPlace(
      id: 'p2',
      category: PlaceCategory.assemblyPoint,
      label: 'Lapangan',
      address: 'Sleman',
      lat: -7.72,
      lng: 110.36,
      isAssemblyPoint: true,
      validationStatus: PlaceValidationStatus.verifiedSafe,
    );
    when(
      () => repo.addAndValidatePlace(
        category: PlaceCategory.assemblyPoint,
        label: 'Lapangan',
        address: 'Sleman',
        lat: -7.72,
        lng: 110.36,
        isAssemblyPoint: true,
        currentPlaces: [initialHome],
      ),
    ).thenAnswer((_) async => newAssembly);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});

    await container.read(placesControllerProvider.notifier).addAndValidatePlace(
          category: PlaceCategory.assemblyPoint,
          label: 'Lapangan',
          address: 'Sleman',
          lat: -7.72,
          lng: 110.36,
          isAssemblyPoint: true,
        );

    final state1 = container.read(placesControllerProvider);
    expect(state1.places.length, 2);
    expect(state1.primaryAssemblyPoint?.id, 'p2');
    expect(state1.places.last.isAssemblyPoint, isFalse);

    final revalidatedHome = initialHome.copyWith(
      validationStatus: PlaceValidationStatus.verifiedSafe,
    );
    when(() => repo.revalidatePlace(any()))
        .thenAnswer((_) async => revalidatedHome);

    await container.read(placesControllerProvider.notifier).revalidatePlace('p1');
    final state2 = container.read(placesControllerProvider);
    expect(
      state2.places.firstWhere((p) => p.id == 'p1').validationStatus,
      PlaceValidationStatus.verifiedSafe,
    );
    verify(() => repo.savePlaces(any())).called(2);
  });

  test('PlacesController resets in-memory places across logout and login', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const initialHome = ImportantPlace(
      id: 'p1',
      category: PlaceCategory.home,
      label: 'Rumah',
      address: 'Sleman',
      lat: -7.71,
      lng: 110.35,
      isAssemblyPoint: true,
    );
    const addedPlace = ImportantPlace(
      id: 'p2',
      category: PlaceCategory.office,
      label: 'Kantor User A',
      address: 'Jogja',
      lat: -7.78,
      lng: 110.36,
    );

    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([initialHome]);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});
    when(
      () => repo.addAndValidatePlace(
        category: PlaceCategory.office,
        label: 'Kantor User A',
        address: 'Jogja',
        lat: -7.78,
        lng: 110.36,
        isAssemblyPoint: false,
        currentPlaces: [initialHome],
      ),
    ).thenAnswer((_) async => addedPlace);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-a',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'User A',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {});
    when(() => authRepo.loginDemoPreview(displayName: 'User B')).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        displayName: 'User B',
      ),
    );

    const groupA = FamilyGroup(
      id: 'fam-a',
      name: 'Keluarga A',
      role: 'coordinator',
      inviteCode: 'FAMA1111',
    );
    final familyRepo = _createStubbedFamilyRepo(groups: [groupA]);
    when(() => repo.fetchRemotePlaces('fam-a'))
        .thenAnswer((_) async => const Right([initialHome]));
    when(
      () => repo.createRemotePlace(
        familyId: 'fam-a',
        name: 'Kantor User A',
        category: PlaceCategory.office,
        address: 'Jogja',
        lat: -7.78,
        lng: 110.36,
        radiusM: any(named: 'radiusM'),
      ),
    ).thenAnswer((_) async => const Right(addedPlace));
    final connectivity = _FakeConnectivityGateway();
    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    expect(container.read(placesControllerProvider).places.length, 1);
    await Future<void>.delayed(Duration.zero);

    await container.read(placesControllerProvider.notifier).addAndValidatePlace(
          category: PlaceCategory.office,
          label: 'Kantor User A',
          address: 'Jogja',
          lat: -7.78,
          lng: 110.36,
          isAssemblyPoint: false,
        );
    expect(container.read(placesControllerProvider).places.length, 2);

    await container.read(authControllerProvider.notifier).logout();
    expect(container.read(placesControllerProvider).places, [initialHome]);

    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'User B');
    expect(container.read(placesControllerProvider).places, [initialHome]);
  });

  test('In-flight addAndValidatePlace and revalidatePlace from prior session do not mutate or persist into new session', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const seedPlace = ImportantPlace(
      id: 'p-seed',
      category: PlaceCategory.home,
      label: 'Rumah Seed',
      address: 'Sleman',
      lat: -7.71,
      lng: 110.35,
      isAssemblyPoint: true,
      validationStatus: PlaceValidationStatus.unchecked,
    );
    const leakedPlaceA = ImportantPlace(
      id: 'p-user-a',
      category: PlaceCategory.office,
      label: 'Kantor User A',
      address: 'Jogja',
      lat: -7.78,
      lng: 110.36,
    );

    final addCompleter = Completer<ImportantPlace>();
    final revalidateCompleter = Completer<ImportantPlace?>();

    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([seedPlace]);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});
    when(
      () => repo.addAndValidatePlace(
        category: PlaceCategory.office,
        label: 'Kantor User A',
        address: 'Jogja',
        lat: -7.78,
        lng: 110.36,
        isAssemblyPoint: false,
        currentPlaces: [seedPlace],
      ),
    ).thenAnswer((_) => addCompleter.future);
    when(() => repo.revalidatePlace(seedPlace))
        .thenAnswer((_) => revalidateCompleter.future);

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-a',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'User A',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {});
    when(() => authRepo.loginDemoPreview(displayName: 'User B')).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        displayName: 'User B',
      ),
    );

    final familyRepo = _createStubbedFamilyRepo();
    final connectivity = _FakeConnectivityGateway();
    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    expect(container.read(placesControllerProvider).places, [seedPlace]);

    // Suspend both addAndValidatePlace and revalidatePlace under User A.
    final addFuture =
        container.read(placesControllerProvider.notifier).addAndValidatePlace(
              category: PlaceCategory.office,
              label: 'Kantor User A',
              address: 'Jogja',
              lat: -7.78,
              lng: 110.36,
              isAssemblyPoint: false,
            );
    final revalidateFuture = container
        .read(placesControllerProvider.notifier)
        .revalidatePlace('p-seed');

    // Switch session: logout -> User B login.
    await container.read(authControllerProvider.notifier).logout();
    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'User B');

    // Resolve User A's in-flight futures after session changed.
    addCompleter.complete(leakedPlaceA);
    revalidateCompleter.complete(
      seedPlace.copyWith(validationStatus: PlaceValidationStatus.verifiedSafe),
    );
    await addFuture;
    await revalidateFuture;

    final userBPlaces = container.read(placesControllerProvider).places;
    expect(userBPlaces.map((p) => p.id).toList(), ['p-seed']);
    expect(
      userBPlaces.first.validationStatus,
      PlaceValidationStatus.unchecked,
    );
    verifyNever(() => repo.savePlaces(any()));
  });

  test('PlacesController + real PlacesRepositoryImpl + SharedPreferences isolate in-flight place across logout -> login', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final localDs = PlacesLocalDatasource(cache);
    final geohazardRepo = _MockGeohazardRepository();
    final uuid = _MockUuid();
    final authRepo = _MockAuthRepository();

    final realPlacesRepo = PlacesRepositoryImpl(
      localDatasource: localDs,
      geohazardRepository: geohazardRepo,
      uuid: uuid,
    );

    var uuidCounter = 0;
    when(() => uuid.v4()).thenAnswer((_) => 'place-${++uuidCounter}');

    final userACheckCompleter = Completer<Either<Failure, GeohazardAssessment>>();
    when(
      () => geohazardRepo.checkLocation(
        lat: -7.78,
        lng: 110.36,
        forceRefresh: true,
      ),
    ).thenAnswer((_) => userACheckCompleter.future);

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-a',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'User A',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {
      await cache.clearUserCaches();
    });
    when(() => authRepo.loginDemoPreview(displayName: 'User B')).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        displayName: 'User B',
      ),
    );

    final familyRepo = _createStubbedFamilyRepo();
    final connectivity = _FakeConnectivityGateway();
    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(realPlacesRepo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    // Live user with empty cache has 0 places (no silent DemoFamilySeed fallback).
    final liveInitialCount = container.read(placesControllerProvider).places.length;
    expect(liveInitialCount, 0);

    // Start in-flight addAndValidatePlace under User A.
    final addAFuture =
        container.read(placesControllerProvider.notifier).addAndValidatePlace(
              category: PlaceCategory.office,
              label: 'Kantor User A',
              address: 'Jogja',
              lat: -7.78,
              lng: 110.36,
              isAssemblyPoint: false,
            );

    await container.read(authControllerProvider.notifier).logout();
    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'User B');

    // Complete User A's geohazard check after User B is active.
    userACheckCompleter.complete(
      Right(
        GeohazardAssessment(
          lat: -7.78,
          lng: 110.36,
          checkedAt: DateTime(2026, 12, 12),
          groundMovementLevel: 'Rendah',
        ),
      ),
    );
    await addAFuture;

    // Neither User B's state nor SharedPreferences contains User A's place.
    final userBState = container.read(placesControllerProvider);
    expect(userBState.places.any((p) => p.label == 'Kantor User A'), isFalse);
    expect(cache.readJson('cuak_important_places'), isNull);

    // User B adding a new place still works and persists cleanly.
    when(
      () => geohazardRepo.checkLocation(
        lat: -7.72,
        lng: 110.35,
        forceRefresh: true,
      ),
    ).thenAnswer(
      (_) async => Right(
        GeohazardAssessment(
          lat: -7.72,
          lng: 110.35,
          checkedAt: DateTime(2026, 12, 12),
          groundMovementLevel: 'Rendah',
        ),
      ),
    );
    await container.read(placesControllerProvider.notifier).addAndValidatePlace(
          category: PlaceCategory.assemblyPoint,
          label: 'Titik Aman User B',
          address: 'Sleman',
          lat: -7.72,
          lng: 110.35,
          isAssemblyPoint: true,
        );
    final persisted = localDs.loadPlaces();
    expect(persisted.any((p) => p.label == 'Titik Aman User B'), isTrue);
    expect(persisted.any((p) => p.label == 'Kantor User A'), isFalse);
  });

  test('PlacesController syncs remote places on activeGroupId, supports deletePlace, and exposes isLoading/error/isStale', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const group1 = FamilyGroup(
      id: 'fam-1',
      name: 'Keluarga 1',
      role: 'coordinator',
      inviteCode: 'FAM11111',
    );
    const group2 = FamilyGroup(
      id: 'fam-2',
      name: 'Keluarga 2',
      role: 'member',
      inviteCode: 'FAM22222',
    );
    final familyRepo = _createStubbedFamilyRepo(groups: [group1, group2]);
    final connectivity = _FakeConnectivityGateway();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();

    final remoteCompleter = Completer<Either<Failure, List<ImportantPlace>>>();
    const place1 = ImportantPlace(
      id: 'pl-1',
      familyId: 'fam-1',
      category: PlaceCategory.shelter,
      label: 'Barak Pakem',
      address: 'Pakem, Sleman',
      lat: -7.65,
      lng: 110.42,
      radiusM: 200,
    );
    const place2 = ImportantPlace(
      id: 'pl-2',
      familyId: 'fam-2',
      category: PlaceCategory.hospital,
      label: 'RSUP Sardjito',
      address: 'Sleman',
      lat: -7.768,
      lng: 110.373,
      radiusM: 150,
    );

    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});
    when(() => repo.fetchRemotePlaces('fam-1'))
        .thenAnswer((_) => remoteCompleter.future);
    when(() => repo.fetchRemotePlaces('fam-2'))
        .thenAnswer((_) async => const Right([place2]));
    when(() => repo.deleteRemotePlace(familyId: 'fam-1', placeId: 'pl-1'))
        .thenAnswer((_) async => const Right(null));
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-live',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-1',
        displayName: 'Budi',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(placesControllerProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(placesControllerProvider).isLoading, isTrue);

    remoteCompleter.complete(const Right([place1]));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final loaded = container.read(placesControllerProvider);
    expect(loaded.isLoading, isFalse);
    expect(loaded.error, isNull);
    expect(loaded.places, [place1]);
    expect(loaded.isStale, isFalse);

    final stale = loaded.copyWith(
      lastUpdatedAt: DateTime.now().subtract(const Duration(minutes: 31)),
    );
    expect(stale.isStale, isTrue);

    // deletePlace removes from remote & state
    final delErr =
        await container.read(placesControllerProvider.notifier).deletePlace('pl-1');
    expect(delErr, isNull);
    expect(container.read(placesControllerProvider).places, isEmpty);
    verify(() => repo.deleteRemotePlace(familyId: 'fam-1', placeId: 'pl-1'))
        .called(1);

    // Switching activeGroupId triggers remote sync for fam-2
    container
        .read(familyWorkspaceControllerProvider.notifier)
        .selectGroup('fam-2');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(placesControllerProvider).places, [place2]);

    // Remote error surfaces non-destructively while keeping existing places
    when(() => repo.fetchRemotePlaces('fam-2'))
        .thenAnswer((_) async => const Left(NetworkFailure('Timeout places')));
    await container.read(placesControllerProvider.notifier).refreshPlaces();
    final errState = container.read(placesControllerProvider);
    expect(errState.error, 'Timeout places');
    expect(errState.places, [place2]);
  });

  test('PlacesController.refreshPlaces & deletePlace guard _authEpoch across logout', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const group1 = FamilyGroup(
      id: 'fam-1',
      name: 'Keluarga 1',
      role: 'coordinator',
      inviteCode: 'FAM11111',
    );
    final familyRepo = _createStubbedFamilyRepo(groups: [group1]);
    final connectivity = _FakeConnectivityGateway();

    const oldPlace = ImportantPlace(
      id: 'pl-old',
      familyId: 'fam-1',
      category: PlaceCategory.home,
      label: 'Rumah Lama',
      address: 'Sleman',
      lat: -7.7,
      lng: 110.3,
    );

    final refreshCompleter = Completer<Either<Failure, List<ImportantPlace>>>();
    final deleteCompleter = Completer<Either<Failure, void>>();

    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([oldPlace]);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});
    when(() => repo.fetchRemotePlaces('fam-1'))
        .thenAnswer((_) => refreshCompleter.future);
    when(() => repo.deleteRemotePlace(familyId: 'fam-1', placeId: 'pl-old'))
        .thenAnswer((_) => deleteCompleter.future);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-a',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-a',
        displayName: 'User A',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(placesControllerProvider);
    await Future<void>.delayed(Duration.zero);

    final delFuture = container
        .read(placesControllerProvider.notifier)
        .deletePlace('pl-old');

    await container.read(authControllerProvider.notifier).logout();

    refreshCompleter.complete(const Right([
      ImportantPlace(
        id: 'pl-leaked',
        familyId: 'fam-1',
        category: PlaceCategory.office,
        label: 'Leaked',
        address: 'Jogja',
        lat: -7.8,
        lng: 110.4,
      ),
    ]));
    deleteCompleter.complete(const Right(null));
    final delMsg = await delFuture;

    expect(delMsg, 'Sesi berubah sebelum lokasi dihapus.');
    expect(
      container
          .read(placesControllerProvider)
          .places
          .any((p) => p.id == 'pl-leaked'),
      isFalse,
    );
  });

  test('Probe 4c: PlacesController _groupEpoch prevents slower fam-1 response or mutations from overwriting fam-2 after selectGroup', () async {
    final repo = _MockPlacesRepository();
    final authRepo = _MockAuthRepository();
    const group1 = FamilyGroup(
      id: 'fam-1',
      name: 'Keluarga 1',
      role: 'coordinator',
      inviteCode: 'FAM11111',
    );
    const group2 = FamilyGroup(
      id: 'fam-2',
      name: 'Keluarga 2',
      role: 'coordinator',
      inviteCode: 'FAM22222',
    );
    final familyRepo = _createStubbedFamilyRepo(groups: [group1, group2]);
    final connectivity = _FakeConnectivityGateway();

    const placeFam1 = ImportantPlace(
      id: 'p-fam1',
      familyId: 'fam-1',
      category: PlaceCategory.shelter,
      label: 'Posko Fam 1',
      address: 'Sleman',
      lat: -7.65,
      lng: 110.42,
    );
    const placeFam2 = ImportantPlace(
      id: 'p-fam2',
      familyId: 'fam-2',
      category: PlaceCategory.hospital,
      label: 'RS Fam 2',
      address: 'Yogyakarta',
      lat: -7.77,
      lng: 110.37,
    );
    const addedFam1 = ImportantPlace(
      id: 'p-fam1-added',
      familyId: 'fam-1',
      category: PlaceCategory.office,
      label: 'Kantor Fam 1',
      address: 'Sleman',
      lat: -7.75,
      lng: 110.38,
    );

    final fam1Completer = Completer<Either<Failure, List<ImportantPlace>>>();
    final fam1AddCompleter = Completer<ImportantPlace>();
    final fam1DeleteCompleter = Completer<Either<Failure, void>>();

    when(() => repo.loadPlaces(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => repo.savePlaces(any())).thenAnswer((_) async {});
    when(() => repo.fetchRemotePlaces('fam-1'))
        .thenAnswer((_) => fam1Completer.future);
    when(() => repo.fetchRemotePlaces('fam-2'))
        .thenAnswer((_) async => const Right([placeFam2]));
    when(
      () => repo.addAndValidatePlace(
        category: PlaceCategory.office,
        label: 'Kantor Fam 1',
        address: 'Sleman',
        lat: -7.75,
        lng: 110.38,
        isAssemblyPoint: false,
        currentPlaces: any(named: 'currentPlaces'),
      ),
    ).thenAnswer((_) => fam1AddCompleter.future);
    when(() => repo.deleteRemotePlace(familyId: 'fam-1', placeId: 'p-fam1'))
        .thenAnswer((_) => fam1DeleteCompleter.future);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-live',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-1',
        displayName: 'Budi',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(placesControllerProvider);
    await Future<void>.delayed(Duration.zero);

    // Start in-flight addAndValidatePlace and deletePlace under fam-1 while fetchRemotePlaces('fam-1') is still pending.
    final addFuture =
        container.read(placesControllerProvider.notifier).addAndValidatePlace(
              category: PlaceCategory.office,
              label: 'Kantor Fam 1',
              address: 'Sleman',
              lat: -7.75,
              lng: 110.38,
              isAssemblyPoint: false,
            );
    final deleteFuture = container
        .read(placesControllerProvider.notifier)
        .deletePlace('p-fam1');

    // Switch active group to fam-2 and let fam-2 resolve first.
    container
        .read(familyWorkspaceControllerProvider.notifier)
        .selectGroup('fam-2');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(placesControllerProvider).places, [placeFam2]);

    clearInteractions(repo);

    // Slower fam-1 responses complete after fam-2 is already active.
    fam1Completer.complete(const Right([placeFam1]));
    fam1AddCompleter.complete(addedFam1);
    fam1DeleteCompleter.complete(const Right(null));
    await addFuture;
    final delMsg = await deleteFuture;

    expect(delMsg, 'Grup aktif berubah sebelum lokasi dihapus.');
    expect(
      container.read(placesControllerProvider).places.map((p) => p.id).toList(),
      ['p-fam2'],
    );
    verifyNever(() => repo.savePlaces(any()));
  });

  test('Probe 3d: PlacesController clears stale cuak_important_places when activeGroupId starts empty and live listFamilies returns []', () async {
    SharedPreferences.setMockInitialValues({
      'cuak_important_places':
          '[{"id":"stale-p1","category":"home","label":"Stale","address":"Old","lat":-7.7,"lng":110.3}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final localDs = PlacesLocalDatasource(cache);
    final geohazardRepo = _MockGeohazardRepository();
    final uuid = _MockUuid();
    final authRepo = _MockAuthRepository();

    final realPlacesRepo = PlacesRepositoryImpl(
      localDatasource: localDs,
      geohazardRepository: geohazardRepo,
      uuid: uuid,
    );

    final listCompleter = Completer<Either<Failure, List<FamilyGroup>>>();
    final familyRepo = _createStubbedFamilyRepo();
    when(() => familyRepo.listFamilies()).thenAnswer((_) => listCompleter.future);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-live',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-1',
        displayName: 'Budi',
      ),
    );

    final connectivity = _FakeConnectivityGateway();
    final container = ProviderContainer(
      overrides: [
        placesRepositoryProvider.overrideWithValue(realPlacesRepo),
        authRepositoryProvider.overrideWithValue(authRepo),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        notificationGatewayProvider.overrideWithValue(_FakeNotificationGateway()),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(placesControllerProvider);
    await Future<void>.delayed(Duration.zero);

    // While ws.isLoading is true, places are not prematurely wiped before server response arrives.
    expect(container.read(familyWorkspaceControllerProvider).isLoading, isTrue);
    expect(
      container.read(placesControllerProvider).places.map((p) => p.id).toList(),
      ['stale-p1'],
    );

    // Once live listFamilies() settles with [], stale places and cache are cleared.
    listCompleter.complete(const Right(<FamilyGroup>[]));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(familyWorkspaceControllerProvider).activeGroupId, '');
    expect(container.read(placesControllerProvider).places, isEmpty);
    expect(localDs.loadPlaces(), isEmpty);
  });
}
