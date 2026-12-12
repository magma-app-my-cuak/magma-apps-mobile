import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/location/location_gateway.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/core/notifications/notification_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/entities/auth_session.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/auth/presentation/providers/auth_provider.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/family_map/presentation/providers/family_workspace_controller.dart';
import 'package:find_my_cuak/features/family_map/presentation/providers/offline_sync_controller.dart';
import 'package:find_my_cuak/features/geohazard/domain/repositories/geohazard_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockGeohazardRepository extends Mock implements GeohazardRepository {}

class _MockLocationGateway extends Mock implements LocationGateway {}

class _MockNotificationGateway extends Mock implements NotificationGateway {
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Stream<NotificationTapPayload> get onNotificationTap => const Stream.empty();

  @override
  Future<NotificationTapPayload?> getInitialTap() async => null;

  @override
  String get platformName => 'android';
}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeConnectivityGateway implements ConnectivityGateway {
  final _ctrl = StreamController<bool>.broadcast();
  bool online = true;

  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;

  @override
  Future<bool> checkOnline() async => online;

  void emit(bool isOnline) {
    online = isOnline;
    _ctrl.add(isOnline);
  }

  Future<void> dispose() => _ctrl.close();
}

void main() {
  setUpAll(() {
    registerFallbackValue(LocationSharingMode.always);
    registerFallbackValue(
      PendingOfflineMutation(
        clientEventId: 'fb',
        kind: 'checkin',
        familyId: 'g1',
        createdAt: DateTime(2026, 12, 12),
      ),
    );
  });

  test('FamilyWorkspaceController optimistic sendSafeCheckIn queues on live backend error, triggerSos notifies, resolveSosForMember & sendFamilyPing update members', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Santoso',
      role: 'coordinator',
      inviteCode: 'CUAK-7842',
    );
    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'unconfirmed',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );
    const raka = FamilyMember(
      userId: 'u-raka',
      displayName: 'Raka Pratama',
      role: 'member',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([group]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me, raka]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-1');
    when(() => familyRepo.listFamilies()).thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([me, raka]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: group, members: [me, raka])),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-budi',
        displayName: 'Budi Santoso',
      ),
    );
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 10,
        recordedAt: DateTime.utc(2026, 12, 12),
        batteryPct: 90,
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    // Let auth and initial microtask settle
    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // 1. Optimistic sendSafeCheckIn with backend failure -> queued offline
    when(
      () => familyRepo.sendSafeCheckIn(
        familyId: 'g1',
        idempotencyKey: 'evt-1',
        lat: -7.79,
        lng: 110.37,
        message: any(named: 'message'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));

    final checkInMsg = await container
        .read(familyWorkspaceControllerProvider.notifier)
        .sendSafeCheckIn(message: 'Aman di rumah');
    expect(checkInMsg, contains('Menunggu sinyal'));
    expect(
      container.read(offlineSyncControllerProvider).pendingQueue.length,
      1,
    );
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.safetyStatus,
      'safe',
    );

    // 2. triggerSos -> marks SOS active + triggers notification
    when(() => familyRepo.newEventId()).thenReturn('evt-2');
    when(
      () => familyRepo.startSos(
        familyId: 'g1',
        idempotencyKey: 'evt-2',
        lat: -7.79,
        lng: 110.37,
      ),
    ).thenAnswer((_) async => const Right('sos-server-1'));

    final sosMsg = await container
        .read(familyWorkspaceControllerProvider.notifier)
        .triggerSos();
    expect(sosMsg, contains('Sinyal SOS'));
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isTrue,
    );
    verify(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).called(1);

    // 3. resolveSosForMember
    when(() => familyRepo.newEventId()).thenReturn('evt-3');
    when(
      () => familyRepo.resolveSos(
        sosId: 'sos-server-1',
        idempotencyKey: 'evt-3',
      ),
    ).thenAnswer((_) async => const Right(null));
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .resolveSosForMember('u-budi');
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isFalse,
    );

    // 4. sendFamilyPing marks other members with hasUnansweredPing
    when(() => familyRepo.newEventId()).thenReturn('evt-4');
    when(
      () => familyRepo.sendFamilyPing(
        familyId: 'g1',
        targetUserId: any(named: 'targetUserId'),
        message: any(named: 'message'),
      ),
    ).thenAnswer(
      (_) async => Right(
        TimelineEntry(
          id: 'ping-1',
          type: EmergencyLogType.familyPing,
          title: 'Ping Keluarga terkirim',
          description: 'Apa kabar?',
          createdAt: DateTime.utc(2026, 12, 12),
          actorUserId: 'u-budi',
        ),
      ),
    );
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .sendFamilyPing();
    final updatedRaka = container
        .read(familyWorkspaceControllerProvider)
        .members
        .firstWhere((m) => m.userId == 'u-raka');
    expect(updatedRaka.hasUnansweredPing, isTrue);
  });

  test('Logout -> Login resets FamilyWorkspaceController and OfflineSyncController state cleanly', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Santoso',
      role: 'coordinator',
      inviteCode: 'CUAK-7842',
    );
    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenAnswer((inv) {
      final isDemo = inv.namedArguments[#isDemoPreview] as bool? ?? false;
      return isDemo ? [group] : [group];
    });
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-sos-a');
    when(() => familyRepo.listFamilies()).thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([me]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: group, members: [me])),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(
      () => familyRepo.startSos(
        familyId: 'g1',
        idempotencyKey: 'evt-sos-a',
        lat: -7.79,
        lng: 110.37,
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 10,
        recordedAt: DateTime.utc(2026, 12, 12),
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-user-a',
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

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isTrue,
    );
    expect(
      container.read(familyWorkspaceControllerProvider).timeline.length,
      1,
    );
    expect(
      container.read(offlineSyncControllerProvider).pendingQueue.length,
      1,
    );

    await container.read(authControllerProvider.notifier).logout();
    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'User B');

    final workspaceAfter = container.read(familyWorkspaceControllerProvider);
    final syncAfter = container.read(offlineSyncControllerProvider);
    expect(workspaceAfter.currentUser?.sosActive, isFalse);
    expect(workspaceAfter.timeline, isEmpty);
    expect(syncAfter.pendingQueue, isEmpty);
  });

  test('FamilyWorkspaceController handles empty cached groups safely and enqueues offline preview triggerSos', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway()..online = false;

    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'unconfirmed',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-offline-sos');
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        displayName: 'Budi',
      ),
    );
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 12,
        recordedAt: DateTime.utc(2026, 12, 12),
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    final initialState = container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(initialState.groups, isEmpty);
    expect(initialState.activeGroupId, '');
    expect(initialState.activeGroup, isNull);

    final sosMsg = await container
        .read(familyWorkspaceControllerProvider.notifier)
        .triggerSos();
    expect(sosMsg, contains('antrean otomatis'));
    expect(
      container.read(offlineSyncControllerProvider).pendingQueue.length,
      1,
    );
    expect(
      container.read(offlineSyncControllerProvider).pendingQueue.first.kind,
      'sos',
    );
  });

  test('In-flight resolveSosForMember from prior session does not mutate new session after logout -> login', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Santoso',
      role: 'coordinator',
      inviteCode: 'CUAK-7842',
    );
    const activeSosMember = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: true,
      activeSosId: 'sos-user-a',
      safetyStatus: 'sos',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    final resolveCompleter = Completer<Either<Failure, void>>();
    var loggedOut = false;

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([group]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenAnswer((_) => loggedOut ? [] : [activeSosMember]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-resolve-a');
    when(() => familyRepo.listFamilies()).thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([activeSosMember]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(
        FamilyDetail(group: group, members: [activeSosMember]),
      ),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(
      () => familyRepo.resolveSos(
        sosId: 'sos-user-a',
        idempotencyKey: 'evt-resolve-a',
      ),
    ).thenAnswer((_) => resolveCompleter.future);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-user-a',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'User A',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {
      loggedOut = true;
    });
    when(() => authRepo.loginDemoPreview(displayName: 'User B')).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        displayName: 'User B',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    clearInteractions(familyRepo);

    final resolveFuture = container
        .read(familyWorkspaceControllerProvider.notifier)
        .resolveSosForMember('u-budi');

    await container.read(authControllerProvider.notifier).logout();
    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'User B');

    resolveCompleter.complete(const Right(null));
    final msg = await resolveFuture;

    expect(msg, 'Sesi berubah sebelum SOS diselesaikan.');
    expect(container.read(familyWorkspaceControllerProvider).timeline, isEmpty);
    verifyNever(() => familyRepo.saveTimeline(any()));
  });

  test('currentUser resolves strictly by authenticated userId without coordinator fallback in live mode', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Inti',
      role: 'member',
      inviteCode: 'REAL1234',
      memberCount: 2,
    );
    const coordBudi = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );
    const memberSiti = FamilyMember(
      userId: 'u-siti-uuid',
      displayName: 'Siti Aminah',
      role: 'member',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([coordBudi, memberSiti]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(
        FamilyDetail(group: group, members: [coordBudi, memberSiti]),
      ),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-siti',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-siti-uuid',
        displayName: 'Siti Aminah',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final state = container.read(familyWorkspaceControllerProvider);
    expect(state.currentUserId, 'u-siti-uuid');
    expect(state.currentUser?.userId, 'u-siti-uuid');
    expect(state.currentUser?.displayName, 'Siti Aminah');
    expect(state.currentUser?.role, 'member');

    // Non-matching userId must return null rather than falling back to u-budi or coordinator.
    final unmatched = state.copyWith(currentUserId: 'u-nonexistent');
    expect(unmatched.currentUser, isNull);
  });

  test('Live backend empty listFamilies yields honest empty state (no DemoFamilySeed), explicit isLoading, error, and isStale', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    final listCompleter = Completer<Either<Failure, List<FamilyGroup>>>();
    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.listFamilies()).thenAnswer((_) => listCompleter.future);
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-new-user',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-new',
        displayName: 'Pengguna Baru',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(familyWorkspaceControllerProvider).isLoading, isTrue);

    listCompleter.complete(const Right(<FamilyGroup>[]));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final emptyState = container.read(familyWorkspaceControllerProvider);
    expect(emptyState.isLoading, isFalse);
    expect(emptyState.isEmpty, isTrue);
    expect(emptyState.groups, isEmpty);
    expect(emptyState.members, isEmpty);
    expect(emptyState.error, isNull);
    expect(emptyState.isStale, isFalse);

    final staleState = emptyState.copyWith(
      lastUpdatedAt: DateTime.now().subtract(const Duration(minutes: 31)),
    );
    expect(staleState.isStale, isTrue);

    // Structured error when listFamilies fails
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Left(NetworkFailure('Server offline')));
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .refreshFromBackend();
    final errState = container.read(familyWorkspaceControllerProvider);
    expect(errState.error, 'Server offline');
    expect(errState.errorFailure, isA<NetworkFailure>());
  });

  test('1-min SOS GPS loop sends storeLocation when online, enqueues offline when disconnected, and cancels on resolve/checkin/logout/dispose', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Inti',
      role: 'coordinator',
      inviteCode: 'REAL1234',
    );
    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    var evtSeq = 0;
    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([group]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.flushMutation(any()))
        .thenAnswer((_) async => const Right(null));
    when(() => familyRepo.newEventId()).thenAnswer((_) => 'evt-${++evtSeq}');
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([me]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: group, members: [me])),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(
      () => familyRepo.startSos(
        familyId: 'g1',
        idempotencyKey: any(named: 'idempotencyKey'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
      ),
    ).thenAnswer((_) async => const Right('sos-live-1'));
    when(
      () => familyRepo.resolveSos(
        sosId: 'sos-live-1',
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Right(null));
    when(
      () => familyRepo.sendSafeCheckIn(
        familyId: 'g1',
        idempotencyKey: any(named: 'idempotencyKey'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        message: any(named: 'message'),
      ),
    ).thenAnswer((_) async => const Right('chk-1'));
    when(
      () => familyRepo.storeLocation(
        clientEventId: any(named: 'clientEventId'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        accuracyM: any(named: 'accuracyM'),
        recordedAt: any(named: 'recordedAt'),
        batteryPct: any(named: 'batteryPct'),
      ),
    ).thenAnswer(
      (_) async => const Right(
        StoreLocationsOutcome(
          results: [LocationStoreResult(clientEventId: 'x', status: 'accepted')],
        ),
      ),
    );
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 8,
        recordedAt: DateTime.utc(2026, 12, 12, 9, 0),
        batteryPct: 88,
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-budi',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-budi',
        displayName: 'Budi',
      ),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        sosGpsIntervalProvider.overrideWithValue(const Duration(milliseconds: 25)),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Trigger SOS -> starts periodic loop
    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    await Future<void>.delayed(const Duration(milliseconds: 70));

    verify(
      () => familyRepo.storeLocation(
        clientEventId: any(named: 'clientEventId'),
        lat: -7.79,
        lng: 110.37,
        accuracyM: 8,
        recordedAt: any(named: 'recordedAt'),
        batteryPct: 88,
      ),
    ).called(greaterThanOrEqualTo(1));

    // Go offline -> loop enqueues PendingOfflineMutation(kind: 'location')
    connectivity.emit(false);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(
      container
          .read(offlineSyncControllerProvider)
          .pendingQueue
          .any((m) => m.kind == 'location'),
      isTrue,
    );

    // Resolve SOS -> stops periodic loop (no further storeLocation/capture calls)
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .resolveSosForMember('u-budi');
    clearInteractions(locationGateway);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    verifyNever(() => locationGateway.captureCurrentLocation());

    // Start SOS again, then cancel via sendSafeCheckIn
    connectivity.emit(true);
    await Future<void>.delayed(Duration.zero);
    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .sendSafeCheckIn();
    clearInteractions(locationGateway);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    verifyNever(() => locationGateway.captureCurrentLocation());

    // Start SOS again, then cancel via logout
    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await container.read(authControllerProvider.notifier).logout();
    clearInteractions(locationGateway);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    verifyNever(() => locationGateway.captureCurrentLocation());
  });

  test('resolveSosForMember resolves activeSosId via timeline sos event and group CRUD/role/remove/ping/sharingMode call BE', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Inti',
      role: 'coordinator',
      inviteCode: 'INIT1234',
      memberCount: 2,
    );
    const coordBudi = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );
    const sosRaka = FamilyMember(
      userId: 'u-raka',
      displayName: 'Raka',
      role: 'member',
      sosActive: true,
      safetyStatus: 'sos',
      locationFreshness: 'fresh',
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([group]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([coordBudi, sosRaka]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveSharingMode(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-1');
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([coordBudi, sosRaka]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(
        FamilyDetail(group: group, members: [coordBudi, sosRaka]),
      ),
    );
    when(() => familyRepo.getFamilyTimeline('g1')).thenAnswer(
      (_) async => Right([
        TimelineEntry(
          id: 'sos-from-timeline-99',
          type: EmergencyLogType.sosTriggered,
          title: 'SOS Raka',
          description: 'Darurat',
          createdAt: DateTime.utc(2026, 12, 12, 8, 0),
          actorUserId: 'u-raka',
          actorName: 'Raka',
        ),
      ]),
    );
    when(
      () => familyRepo.resolveSos(
        sosId: 'sos-from-timeline-99',
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Right(null));
    when(() => familyRepo.extractAndValidateInviteCode('https://cuak.app/join/abcd'))
        .thenReturn((code: 'ABCD', error: null));
    when(() => familyRepo.joinFamily('ABCD')).thenAnswer(
      (_) async => const Right(
        FamilyGroup(
          id: 'g2',
          name: 'Grup Baru',
          role: 'member',
          inviteCode: 'ABCD',
        ),
      ),
    );
    when(() => familyRepo.createFamily('Grup C')).thenAnswer(
      (_) async => const Right(
        FamilyGroup(
          id: 'g3',
          name: 'Grup C',
          role: 'coordinator',
          inviteCode: 'NEW34567',
        ),
      ),
    );
    when(() => familyRepo.rotateInviteCode('g1')).thenAnswer(
      (_) async => Right(
        InviteRotationResult(
          inviteCode: 'ROT88888',
          inviteExpiresAt: DateTime.utc(2026, 12, 13),
        ),
      ),
    );
    when(
      () => familyRepo.updateMemberRole(
        familyId: 'g1',
        userId: 'u-raka',
        role: 'coordinator',
      ),
    ).thenAnswer((_) async => const Right('coordinator'));
    when(
      () => familyRepo.removeOrLeaveMember(
        familyId: 'g1',
        userId: 'u-raka',
      ),
    ).thenAnswer((_) async => const Right(null));
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-budi',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-budi',
        displayName: 'Budi',
        emergencyContact: '+628111',
      ),
    );
    when(
      () => authRepo.updateProfile(
        displayName: 'Budi',
        emergencyContact: '+628111',
        sharingMode: 'emergency_only',
      ),
    ).thenAnswer(
      (_) async => Right(
        AuthSession(
          accessToken: 'jwt-budi',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
          isOfflinePreview: false,
          userId: 'u-budi',
          displayName: 'Budi',
          emergencyContact: '+628111',
          sharingMode: 'emergency_only',
        ),
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // activeSosId resolved from timeline 'sos' event even though /map lacked it
    expect(
      container
          .read(familyWorkspaceControllerProvider)
          .members
          .firstWhere((m) => m.userId == 'u-raka')
          .activeSosId,
      'sos-from-timeline-99',
    );
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .resolveSosForMember('u-raka');
    verify(
      () => familyRepo.resolveSos(
        sosId: 'sos-from-timeline-99',
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).called(1);

    // rotateInviteCode
    expect(
      await container
          .read(familyWorkspaceControllerProvider.notifier)
          .rotateInviteCode(),
      isNull,
    );
    expect(
      container
          .read(familyWorkspaceControllerProvider)
          .activeGroup
          ?.inviteCode,
      'ROT88888',
    );

    // updateMemberRole
    expect(
      await container
          .read(familyWorkspaceControllerProvider.notifier)
          .updateMemberRole(userId: 'u-raka', role: 'coordinator'),
      isNull,
    );
    expect(
      container
          .read(familyWorkspaceControllerProvider)
          .members
          .firstWhere((m) => m.userId == 'u-raka')
          .role,
      'coordinator',
    );

    // setSharingMode syncs PATCH /me
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .setSharingMode(LocationSharingMode.emergencyOnly);
    verify(
      () => authRepo.updateProfile(
        displayName: 'Budi',
        emergencyContact: '+628111',
        sharingMode: 'emergency_only',
      ),
    ).called(1);

    // joinGroupByCode with deep link
    expect(
      await container
          .read(familyWorkspaceControllerProvider.notifier)
          .joinGroupByCode('https://cuak.app/join/abcd'),
      isNull,
    );
    verify(() => familyRepo.joinFamily('ABCD')).called(1);

    // createGroup
    expect(
      await container
          .read(familyWorkspaceControllerProvider.notifier)
          .createGroup('Grup C'),
      isNull,
    );
    verify(() => familyRepo.createFamily('Grup C')).called(1);

    // removeOrLeaveMember
    expect(
      await container
          .read(familyWorkspaceControllerProvider.notifier)
          .removeOrLeaveMember('u-raka'),
      isNull,
    );
    verify(
      () => familyRepo.removeOrLeaveMember(familyId: 'g1', userId: 'u-raka'),
    ).called(1);
  });

  test('Probe 4d: FamilyWorkspaceController _refreshEpoch prevents slower fam-1 getFamilyMap from reverting selectGroup(fam-2)', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const fam1 = FamilyGroup(
      id: 'fam-1',
      name: 'Keluarga 1',
      role: 'coordinator',
      inviteCode: 'FAM11111',
    );
    const fam2 = FamilyGroup(
      id: 'fam-2',
      name: 'Keluarga 2',
      role: 'member',
      inviteCode: 'FAM22222',
    );
    const member1 = FamilyMember(
      userId: 'u-1',
      displayName: 'Budi',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );
    const member2 = FamilyMember(
      userId: 'u-2',
      displayName: 'Siti',
      role: 'member',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );

    final fam1MapCompleter = Completer<Either<Failure, List<FamilyMember>>>();

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([fam1, fam2]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Right([fam1, fam2]));
    when(() => familyRepo.getFamilyMap('fam-1'))
        .thenAnswer((_) => fam1MapCompleter.future);
    when(() => familyRepo.getFamilyMap('fam-2'))
        .thenAnswer((_) async => const Right([member2]));
    when(() => familyRepo.getFamilyDetail('fam-1')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: fam1, members: [member1])),
    );
    when(() => familyRepo.getFamilyDetail('fam-2')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: fam2, members: [member2])),
    );
    when(() => familyRepo.getFamilyTimeline(any()))
        .thenAnswer((_) async => const Right([]));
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
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(Duration.zero);

    // fam-1's getFamilyMap('fam-1') is in flight; switch to fam-2.
    container
        .read(familyWorkspaceControllerProvider.notifier)
        .selectGroup('fam-2');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(familyWorkspaceControllerProvider).activeGroupId, 'fam-2');
    expect(
      container
          .read(familyWorkspaceControllerProvider)
          .members
          .map((m) => m.userId)
          .toList(),
      ['u-2'],
    );

    // Slower fam-1 response resolves afterwards and must NOT revert activeGroupId or members.
    fam1MapCompleter.complete(const Right([member1]));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final finalState = container.read(familyWorkspaceControllerProvider);
    expect(finalState.activeGroupId, 'fam-2');
    expect(finalState.members.map((m) => m.userId).toList(), ['u-2']);
  });

  test('Probe 2d: offline_preview removeOrLeaveMember(self) with >=2 groups stops SOS GPS timer and clears self sosActive', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const g1 = FamilyGroup(
      id: 'g1',
      name: 'Keluarga 1',
      role: 'member',
      inviteCode: 'DEMO1111',
    );
    const g2 = FamilyGroup(
      id: 'g2',
      name: 'Keluarga 2',
      role: 'member',
      inviteCode: 'DEMO2222',
    );
    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi',
      role: 'member',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([g1, g2]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenReturn('evt-demo-sos');
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 10,
        recordedAt: DateTime.utc(2026, 12, 12),
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'cuak_demo_preview_session',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
        isOfflinePreview: true,
        userId: 'u-budi',
        displayName: 'Budi',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        sosGpsIntervalProvider.overrideWithValue(const Duration(milliseconds: 25)),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(Duration.zero);

    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isTrue,
    );

    final err = await container
        .read(familyWorkspaceControllerProvider.notifier)
        .removeOrLeaveMember('u-budi');
    expect(err, isNull);
    expect(
      container.read(familyWorkspaceControllerProvider).activeGroupId,
      'g2',
    );
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isFalse,
    );

    clearInteractions(locationGateway);
    await Future<void>.delayed(const Duration(milliseconds: 70));
    verifyNever(() => locationGateway.captureCurrentLocation());
  });

  test('Probe 2e: _transmitSosGpsTick does not enqueue location mutation when resolveSosForMember(self) finishes during in-flight storeLocation failure', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga Inti',
      role: 'coordinator',
      inviteCode: 'REAL1234',
    );
    const me = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
      lat: -7.78,
      lng: 110.36,
    );

    final storeLocationCompleter =
        Completer<Either<Failure, StoreLocationsOutcome>>();
    var evtSeq = 0;

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([group]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([me]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => familyRepo.newEventId()).thenAnswer((_) => 'evt-${++evtSeq}');
    when(() => familyRepo.listFamilies())
        .thenAnswer((_) async => const Right([group]));
    when(() => familyRepo.getFamilyMap('g1'))
        .thenAnswer((_) async => const Right([me]));
    when(() => familyRepo.getFamilyDetail('g1')).thenAnswer(
      (_) async => const Right(FamilyDetail(group: group, members: [me])),
    );
    when(() => familyRepo.getFamilyTimeline('g1'))
        .thenAnswer((_) async => const Right([]));
    when(
      () => geohazardRepo.checkLocation(
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
    when(
      () => familyRepo.startSos(
        familyId: 'g1',
        idempotencyKey: any(named: 'idempotencyKey'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
      ),
    ).thenAnswer((_) async => const Right('sos-1'));
    when(
      () => familyRepo.resolveSos(
        sosId: 'sos-1',
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Right(null));
    when(
      () => familyRepo.storeLocation(
        clientEventId: any(named: 'clientEventId'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        accuracyM: any(named: 'accuracyM'),
        recordedAt: any(named: 'recordedAt'),
        batteryPct: any(named: 'batteryPct'),
      ),
    ).thenAnswer((_) => storeLocationCompleter.future);
    when(() => locationGateway.captureCurrentLocation()).thenAnswer(
      (_) async => DeviceLocationSnapshot(
        lat: -7.79,
        lng: 110.37,
        accuracyM: 8,
        recordedAt: DateTime.utc(2026, 12, 12, 9, 0),
        batteryPct: 88,
      ),
    );
    when(
      () => notifGateway.showSosNotification(
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-budi',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-budi',
        displayName: 'Budi',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        sosGpsIntervalProvider.overrideWithValue(const Duration(milliseconds: 20)),
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(Duration.zero);

    await container.read(familyWorkspaceControllerProvider.notifier).triggerSos();
    // Wait until the first periodic tick suspends inside storeLocation().
    await Future<void>.delayed(const Duration(milliseconds: 35));
    verify(
      () => familyRepo.storeLocation(
        clientEventId: any(named: 'clientEventId'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        accuracyM: any(named: 'accuracyM'),
        recordedAt: any(named: 'recordedAt'),
        batteryPct: any(named: 'batteryPct'),
      ),
    ).called(1);

    // Resolve SOS while storeLocation is still in flight.
    await container
        .read(familyWorkspaceControllerProvider.notifier)
        .resolveSosForMember('u-budi');
    expect(
      container.read(familyWorkspaceControllerProvider).currentUser?.sosActive,
      isFalse,
    );

    // storeLocation fails afterwards -> must NOT enqueue PendingOfflineMutation(kind: 'location').
    storeLocationCompleter.complete(const Left(NetworkFailure('Timeout')));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(
      container
          .read(offlineSyncControllerProvider)
          .pendingQueue
          .where((m) => m.kind == 'location'),
      isEmpty,
    );
  });

  test('setSharingMode propagates updateProfile failure and reverts local sharingMode', () async {
    final familyRepo = _MockFamilyRepository();
    final geohazardRepo = _MockGeohazardRepository();
    final locationGateway = _MockLocationGateway();
    final notifGateway = _MockNotificationGateway();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
        .thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => familyRepo.saveSharingMode(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedGroups(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveCachedMembers(any())).thenAnswer((_) async {});
    when(() => familyRepo.saveTimeline(any())).thenAnswer((_) async {});
    when(() => familyRepo.listFamilies()).thenAnswer((_) async => const Right([]));
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt-budi',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        userId: 'u-budi',
        displayName: 'Budi',
        emergencyContact: '+628111',
        sharingMode: 'always',
      ),
    );
    when(
      () => authRepo.updateProfile(
        displayName: 'Budi',
        emergencyContact: '+628111',
        sharingMode: 'paused',
      ),
    ).thenAnswer((_) async => const Left(NetworkFailure('Gagal sinkronisasi privasi')));

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(familyRepo),
        geohazardRepositoryProvider.overrideWithValue(geohazardRepo),
        locationGatewayProvider.overrideWithValue(locationGateway),
        notificationGatewayProvider.overrideWithValue(notifGateway),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    container.read(familyWorkspaceControllerProvider);
    await Future<void>.delayed(Duration.zero);

    final err = await container
        .read(familyWorkspaceControllerProvider.notifier)
        .setSharingMode(LocationSharingMode.paused);

    expect(err, 'Gagal sinkronisasi privasi');
    final st = container.read(familyWorkspaceControllerProvider);
    expect(st.sharingMode, LocationSharingMode.always);
    expect(st.error, 'Gagal sinkronisasi privasi');
  });
}
