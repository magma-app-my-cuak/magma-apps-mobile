import 'dart:async';
import 'package:dio/dio.dart';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/core/error/dio_error_mapper.dart';
import 'package:find_my_cuak/core/error/exceptions.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/network/api_endpoints.dart';
import 'package:find_my_cuak/core/notifications/notification_gateway.dart';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/core/storage/secure_storage_service.dart';
import 'package:find_my_cuak/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:find_my_cuak/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:find_my_cuak/features/auth/domain/entities/auth_session.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockDio extends Mock implements Dio {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockLocalCache extends Mock implements LocalCacheService {}

class _MockFirebaseAuth extends Mock implements FirebaseAuthDataSource {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeNotificationGateway implements NotificationGateway {
  final _tokenRefreshController = StreamController<String>.broadcast();
  final _tapController = StreamController<NotificationTapPayload>.broadcast();
  String? currentToken;
  String platform = 'android';
  NotificationTapPayload? initialTap;

  @override
  String? get fcmToken => currentToken;

  @override
  String get platformName => platform;

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshController.stream;

  @override
  Stream<NotificationTapPayload> get onNotificationTap => _tapController.stream;

  @override
  Future<NotificationTapPayload?> getInitialTap() async => initialTap;

  @override
  Future<String?> refreshFcmToken() async => currentToken;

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

  void emitTokenRefresh(String token) {
    currentToken = token;
    _tokenRefreshController.add(token);
  }

  Future<void> dispose() async {
    await _tokenRefreshController.close();
    await _tapController.close();
  }
}

class _FakeSecureStorage implements SecureStorageService {
  String? _token;
  DateTime? _expiry;
  String? _mode;

  @override
  Future<void> saveSession({
    required String accessToken,
    required DateTime expiresAt,
    required String mode,
  }) async {
    _token = accessToken;
    _expiry = expiresAt;
    _mode = mode;
  }

  @override
  Future<String?> readAccessToken() async => _token;

  @override
  Future<DateTime?> readTokenExpiry() async => _expiry;

  @override
  Future<String?> readSessionMode() async => _mode;

  @override
  Future<void> clearSession() async {
    _token = null;
    _expiry = null;
    _mode = null;
  }
}

void main() {
  late _MockDio dio;
  late _MockSecureStorage secureStorage;
  late _MockLocalCache localCache;
  late _MockFirebaseAuth firebaseAuth;
  late _FakeNotificationGateway notificationGateway;
  late AuthRepositoryImpl repo;

  setUp(() {
    dio = _MockDio();
    secureStorage = _MockSecureStorage();
    localCache = _MockLocalCache();
    firebaseAuth = _MockFirebaseAuth();
    notificationGateway = _FakeNotificationGateway();
    repo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: secureStorage,
      localCache: localCache,
      firebaseAuthDataSource: firebaseAuth,
      notificationGateway: notificationGateway,
    );
  });

  tearDown(() async {
    await notificationGateway.dispose();
  });

  test('mapDioException and mapExceptionToFailure distinguish 403, 409, 400, and 422', () {
    DioException buildBadResponse(int statusCode, String message) {
      return DioException(
        requestOptions: RequestOptions(path: '/api/v1/test'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/test'),
          statusCode: statusCode,
          data: {
            'request_id': 'req-1',
            'payload': {
              'error': {'code': statusCode, 'message': message},
            },
          },
        ),
      );
    }

    final ex403 = mapDioException(buildBadResponse(403, 'Hanya koordinator'));
    expect(ex403, isA<ForbiddenException>());
    expect(ex403.statusCode, 403);
    expect(mapExceptionToFailure(ex403), isA<ForbiddenFailure>());

    final ex409 = mapDioException(buildBadResponse(409, 'Kode kedaluwarsa'));
    expect(ex409, isA<ConflictException>());
    expect(ex409.statusCode, 409);
    expect(mapExceptionToFailure(ex409), isA<ConflictFailure>());

    final ex400 = mapDioException(buildBadResponse(400, 'UUID invalid'));
    expect(ex400, isA<ValidationException>());
    expect(ex400.statusCode, 400);
    expect(mapExceptionToFailure(ex400), isA<ValidationFailure>());

    final ex422 = mapDioException(buildBadResponse(422, 'Field wajib'));
    expect(ex422, isA<ValidationException>());
    expect(ex422.statusCode, 422);
    expect(mapExceptionToFailure(ex422), isA<ValidationFailure>());
  });

  test('NotificationTapPayload.fromDataMap normalizes event_type, type, and category', () {
    final sos = NotificationTapPayload.fromDataMap({
      'event_type': 'sos_started',
      'family_id': 'fam-1',
      'sos_id': 'sos-1',
    });
    expect(sos.eventType, 'sos_started');
    expect(sos.familyId, 'fam-1');
    expect(sos.sosId, 'sos-1');

    final ping = NotificationTapPayload.fromDataMap({
      'type': 'ping',
      'family_id': 'fam-2',
      'ping_id': 'ping-1',
    });
    expect(ping.eventType, 'family_ping');
    expect(ping.pingId, 'ping-1');

    final hazard = NotificationTapPayload.fromDataMap({
      'category': 'tsunami',
      'hazard_type': 'earthquake',
      'source_id': 'eq-1',
      'lat': '-7.95',
      'lng': 110.35,
    });
    expect(hazard.eventType, 'magma_hazard');
    expect(hazard.hazardType, 'earthquake');
    expect(hazard.lat, -7.95);
    expect(hazard.lng, 110.35);
  });

  test('restoreSession returns session when valid, refreshes /me best-effort, and clears when expired', () async {
    final future = DateTime.now().add(const Duration(hours: 1));
    when(() => secureStorage.readAccessToken()).thenAnswer((_) async => 'jwt');
    when(() => secureStorage.readTokenExpiry()).thenAnswer((_) async => future);
    when(() => secureStorage.readSessionMode()).thenAnswer((_) async => 'live');
    when(() => localCache.readString('cuak_user_id')).thenReturn('u-1');
    when(() => localCache.readString('cuak_user_display_name'))
        .thenReturn('Siti');
    when(() => localCache.readString('cuak_user_phone')).thenReturn(null);
    when(() => localCache.readString('cuak_user_emergency_contact'))
        .thenReturn('+6281111');
    when(() => localCache.readString('cuak_sharing_mode')).thenReturn('always');
    when(() => dio.get<Map<String, dynamic>>(ApiEndpoints.me)).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: ApiEndpoints.me),
        type: DioExceptionType.connectionError,
      ),
    );

    // Offline cold start must still return cached session safely
    final valid = await repo.restoreSession();
    expect(valid?.userId, 'u-1');
    expect(valid?.displayName, 'Siti');
    expect(valid?.isOfflinePreview, isFalse);

    final past = DateTime.now().subtract(const Duration(minutes: 5));
    when(() => secureStorage.readTokenExpiry()).thenAnswer((_) async => past);
    when(() => secureStorage.clearSession()).thenAnswer((_) async {});

    final expired = await repo.restoreSession();
    expect(expired, isNull);
    verify(() => secureStorage.clearSession()).called(1);
  });

  test('loginWithBackend validates empty tokens, exchanges demoToken, fetches GET /me, and registers FCM token', () async {
    final empty = await repo.loginWithBackend();
    expect(empty.isLeft(), isTrue);
    empty.fold(
      (f) => expect(f, isA<ValidationFailure>()),
      (_) => fail('Expected Left'),
    );

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final realCache = LocalCacheService(prefs);
    final fakeSecure = _FakeSecureStorage();
    notificationGateway.currentToken = 'fcm-token-123';
    notificationGateway.platform = 'android';

    final liveRepo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: fakeSecure,
      localCache: realCache,
      firebaseAuthDataSource: firebaseAuth,
      notificationGateway: notificationGateway,
    );

    final expiresAt = DateTime.utc(2026, 12, 13);
    when(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.mobileLogin,
        data: {'demo_token': 'demo-secret'},
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.mobileLogin),
        statusCode: 200,
        data: {
          'payload': {
            'access_token': 'cuak-jwt',
            'expires_at': expiresAt.toIso8601String(),
          },
        },
      ),
    );
    when(() => dio.get<Map<String, dynamic>>(ApiEndpoints.me)).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.me),
        statusCode: 200,
        data: {
          'payload': {
            'id': 'user-uuid-42',
            'display_name': 'Siti Server',
            'phone_e164': '+628123456789',
            'emergency_contact': '+628999000111',
            'sharing_mode': 'emergency_only',
          },
        },
      ),
    );
    when(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.meDevices,
        data: {
          'token': 'fcm-token-123',
          'platform': 'android',
        },
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.meDevices),
        statusCode: 200,
        data: {
          'payload': {
            'id': 'dev-1',
            'platform': 'android',
            'updated_at': expiresAt.toIso8601String(),
          },
        },
      ),
    );

    final ok = await liveRepo.loginWithBackend(
      demoToken: 'demo-secret',
      displayName: 'Budi',
    );
    expect(ok.isRight(), isTrue);
    final session = ok.toOption().toNullable()!;
    expect(session.accessToken, 'cuak-jwt');
    expect(session.userId, 'user-uuid-42');
    expect(session.displayName, 'Siti Server');
    expect(session.phoneE164, '+628123456789');
    expect(session.emergencyContact, '+628999000111');
    expect(session.sharingMode, 'emergency_only');
    expect(realCache.readString('cuak_user_id'), 'user-uuid-42');
    expect(realCache.readString('cuak_last_fcm_token'), 'fcm-token-123');

    verify(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.meDevices,
        data: {'token': 'fcm-token-123', 'platform': 'android'},
      ),
    ).called(1);
  });

  test('updateProfile calls PATCH /api/v1/me in live mode (clearing empty emergency_contact to null) and skips network in offline_preview', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final realCache = LocalCacheService(prefs);
    final fakeSecure = _FakeSecureStorage();

    final liveRepo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: fakeSecure,
      localCache: realCache,
      firebaseAuthDataSource: firebaseAuth,
      notificationGateway: notificationGateway,
    );

    await fakeSecure.saveSession(
      accessToken: 'jwt-live',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      mode: 'live',
    );

    when(
      () => dio.patch<Map<String, dynamic>>(
        ApiEndpoints.me,
        data: {
          'display_name': 'Budi Updated',
          'emergency_contact': null,
          'sharing_mode': 'paused',
        },
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.me),
        statusCode: 200,
        data: {
          'payload': {
            'id': 'user-uuid-1',
            'display_name': 'Budi Updated',
            'phone_e164': null,
            'emergency_contact': null,
            'sharing_mode': 'paused',
          },
        },
      ),
    );

    final res = await liveRepo.updateProfile(
      displayName: 'Budi Updated',
      emergencyContact: '   ',
      sharingMode: 'paused',
    );
    expect(res.isRight(), isTrue);
    final updated = res.toOption().toNullable()!;
    expect(updated.displayName, 'Budi Updated');
    expect(updated.emergencyContact, '');
    expect(updated.sharingMode, 'paused');
    expect(realCache.readString('cuak_sharing_mode'), 'paused');

    // Offline preview should not call PATCH /me
    await liveRepo.loginDemoPreview(displayName: 'Demo');
    final previewRes = await liveRepo.updateProfile(
      displayName: 'Demo Edited',
      emergencyContact: '+628111',
      sharingMode: 'emergency_only',
    );
    expect(previewRes.isRight(), isTrue);
    verifyNever(
      () => dio.patch<Map<String, dynamic>>(
        ApiEndpoints.me,
        data: {
          'display_name': 'Demo Edited',
          'emergency_contact': '+628111',
          'sharing_mode': 'emergency_only',
        },
      ),
    );
  });

  test('registerDeviceToken skips in offline_preview or when token is empty', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final realCache = LocalCacheService(prefs);
    final fakeSecure = _FakeSecureStorage();

    final testRepo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: fakeSecure,
      localCache: realCache,
      firebaseAuthDataSource: firebaseAuth,
      notificationGateway: notificationGateway,
    );

    await testRepo.loginDemoPreview(displayName: 'Demo');
    notificationGateway.currentToken = 'demo-fcm-token';
    final previewSkip = await testRepo.registerDeviceToken();
    expect(previewSkip.isRight(), isTrue);

    await fakeSecure.saveSession(
      accessToken: 'jwt-live',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      mode: 'live',
    );
    notificationGateway.currentToken = '   ';
    final emptySkip = await testRepo.registerDeviceToken();
    expect(emptySkip.isRight(), isTrue);

    verifyNever(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.meDevices,
        data: any(named: 'data'),
      ),
    );
  });

  test('AuthController registers refreshed FCM token in live mode and ignores in offline_preview', () async {
    final mockAuthRepo = _MockAuthRepository();
    final liveSession = AuthSession(
      accessToken: 'jwt-live',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      isOfflinePreview: false,
      userId: 'u-1',
      displayName: 'Budi',
    );
    when(() => mockAuthRepo.restoreSession())
        .thenAnswer((_) async => liveSession);
    when(() => mockAuthRepo.registerDeviceToken(token: 'rotated-fcm-1'))
        .thenAnswer((_) async => const Right(null));

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        notificationGatewayProvider.overrideWithValue(notificationGateway),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    notificationGateway.emitTokenRefresh('rotated-fcm-1');
    await Future<void>.delayed(Duration.zero);

    verify(() => mockAuthRepo.registerDeviceToken(token: 'rotated-fcm-1'))
        .called(1);

    // Switch to demo preview and verify new token refresh is ignored
    when(() => mockAuthRepo.loginDemoPreview(displayName: 'Demo')).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'demo',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        isOfflinePreview: true,
        displayName: 'Demo',
      ),
    );
    await container
        .read(authControllerProvider.notifier)
        .loginDemoPreview(displayName: 'Demo');
    notificationGateway.emitTokenRefresh('rotated-fcm-2');
    await Future<void>.delayed(Duration.zero);

    verifyNever(() => mockAuthRepo.registerDeviceToken(token: 'rotated-fcm-2'));
  });

  test('Probe 1c: AuthController ignores onTokenRefresh while logout() is in flight', () async {
    final mockAuthRepo = _MockAuthRepository();
    final logoutCompleter = Completer<void>();
    final liveSession = AuthSession(
      accessToken: 'jwt-live',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      isOfflinePreview: false,
      userId: 'u-1',
      displayName: 'Budi',
    );
    when(() => mockAuthRepo.restoreSession())
        .thenAnswer((_) async => liveSession);
    when(() => mockAuthRepo.logout()).thenAnswer((_) => logoutCompleter.future);
    when(() => mockAuthRepo.registerDeviceToken(token: any(named: 'token')))
        .thenAnswer((_) async => const Right(null));

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        notificationGatewayProvider.overrideWithValue(notificationGateway),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);

    final logoutFuture = container.read(authControllerProvider.notifier).logout();
    notificationGateway.emitTokenRefresh('rotated-during-logout');
    await Future<void>.delayed(Duration.zero);

    verifyNever(
      () => mockAuthRepo.registerDeviceToken(token: 'rotated-during-logout'),
    );

    logoutCompleter.complete();
    await logoutFuture;
    expect(container.read(authControllerProvider).valueOrNull, isNull);
  });

  test('loginWithFirebaseEmail delegates to FirebaseAuthDataSource then BE login', () async {
    when(
      () => firebaseAuth.signInWithEmail(
        email: 'a@b.com',
        password: 'password123',
      ),
    ).thenAnswer(
      (_) async =>
          const Left(ValidationFailure('Email atau kata sandi salah.')),
    );

    final failed = await repo.loginWithFirebaseEmail(
      email: 'a@b.com',
      password: 'password123',
    );
    expect(failed.isLeft(), isTrue);
  });

  test('loginDemoPreview, updateProfile, and logout persist and clear state', () async {
    when(
      () => secureStorage.saveSession(
        accessToken: any(named: 'accessToken'),
        expiresAt: any(named: 'expiresAt'),
        mode: 'offline_preview',
      ),
    ).thenAnswer((_) async {});
    when(() => secureStorage.readSessionMode())
        .thenAnswer((_) async => 'offline_preview');
    when(() => secureStorage.readAccessToken())
        .thenAnswer((_) async => 'cuak_demo_preview_session');
    when(() => secureStorage.readTokenExpiry())
        .thenAnswer((_) async => DateTime.now().add(const Duration(days: 7)));
    when(() => localCache.writeString(any(), any())).thenAnswer((_) async {});
    when(() => localCache.readString(any())).thenReturn(null);
    when(() => localCache.readString('cuak_user_emergency_contact'))
        .thenReturn(null);

    final preview = await repo.loginDemoPreview(displayName: 'Tester');
    expect(preview.isOfflinePreview, isTrue);
    expect(preview.displayName, 'Tester');
    expect(preview.emergencyContact, '+6281227001122');

    await repo.updateProfile(
      displayName: 'Budi Baru',
      emergencyContact: '+628999',
    );
    verify(() => localCache.writeString('cuak_user_display_name', 'Budi Baru'))
        .called(1);
    verify(
      () => localCache.writeString('cuak_user_emergency_contact', '+628999'),
    ).called(1);

    when(() => firebaseAuth.signOut()).thenAnswer((_) async {});
    when(() => secureStorage.clearSession()).thenAnswer((_) async {});
    when(() => localCache.clearUserCaches()).thenAnswer((_) async {});
    await repo.logout();
    verify(() => firebaseAuth.signOut()).called(1);
    verify(() => secureStorage.clearSession()).called(1);
    verify(() => localCache.clearUserCaches()).called(1);
  });

  test('LocalCacheService.clearUserCaches removes all 12 user-scoped cache keys', () async {
    SharedPreferences.setMockInitialValues({
      'cuak_cached_members': '[]',
      'cuak_cached_groups': '[]',
      'cuak_offline_queue': '[]',
      'cuak_timeline_events': '[]',
      'cuak_geohazard_cache': '{}',
      'cuak_important_places': '[]',
      'cuak_sharing_mode': 'always',
      'cuak_user_id': 'u-1',
      'cuak_user_display_name': 'User A',
      'cuak_user_phone': '+628111',
      'cuak_user_emergency_contact': '+628999999999',
      'cuak_last_fcm_token': 'fcm-1',
    });
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);

    await cache.clearUserCaches();

    expect(cache.readJson('cuak_cached_members'), isNull);
    expect(cache.readJson('cuak_cached_groups'), isNull);
    expect(cache.readJson('cuak_offline_queue'), isNull);
    expect(cache.readJson('cuak_timeline_events'), isNull);
    expect(cache.readJson('cuak_geohazard_cache'), isNull);
    expect(cache.readJson('cuak_important_places'), isNull);
    expect(cache.readString('cuak_sharing_mode'), isNull);
    expect(cache.readString('cuak_user_id'), isNull);
    expect(cache.readString('cuak_user_display_name'), isNull);
    expect(cache.readString('cuak_user_phone'), isNull);
    expect(cache.readString('cuak_user_emergency_contact'), isNull);
    expect(cache.readString('cuak_last_fcm_token'), isNull);
  });

  test('logout clears profile caches so subsequent loginDemoPreview does not leak emergencyContact or displayName', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final realCache = LocalCacheService(prefs);
    final fakeSecure = _FakeSecureStorage();
    when(() => firebaseAuth.signOut()).thenAnswer((_) async {});

    final realRepo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: fakeSecure,
      localCache: realCache,
      firebaseAuthDataSource: firebaseAuth,
    );

    await realRepo.loginDemoPreview(displayName: 'User A');
    await realRepo.updateProfile(
      displayName: 'User A Edited',
      emergencyContact: '+628999999999',
    );

    // Same-session persistence via restoreSession preserves updated profile.
    final restoredA = await realRepo.restoreSession();
    expect(restoredA?.displayName, 'User A Edited');
    expect(restoredA?.emergencyContact, '+628999999999');

    await realRepo.logout();

    final userBSession = await realRepo.loginDemoPreview(displayName: 'User B');
    expect(userBSession.displayName, 'User B');
    expect(userBSession.emergencyContact, '+6281227001122');
  });

  test('direct account switch via loginWithBackend or loginDemoPreview without logout clears prior user caches, while failed login preserves them', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final realCache = LocalCacheService(prefs);
    final fakeSecure = _FakeSecureStorage();
    when(() => firebaseAuth.signOut()).thenAnswer((_) async {});

    final realRepo = AuthRepositoryImpl(
      backendDio: dio,
      secureStorage: fakeSecure,
      localCache: realCache,
      firebaseAuthDataSource: firebaseAuth,
    );

    // User A sets profile and offline caches.
    await realRepo.loginDemoPreview(displayName: 'User A');
    await realRepo.updateProfile(
      displayName: 'User A',
      emergencyContact: '+628999999999',
    );
    await realCache.writeJson('cuak_offline_queue', [
      {'client_event_id': 'evt-a', 'kind': 'sos', 'family_id': 'g1'},
    ]);
    await realCache.writeJson('cuak_important_places', [
      {'id': 'p-user-a', 'label': 'Kantor A', 'lat': -7.7, 'lng': 110.3},
    ]);

    // Failed backend login must NOT wipe User A's active caches.
    when(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.mobileLogin,
        data: {'demo_token': 'bad-token'},
      ),
    ).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: ApiEndpoints.mobileLogin),
        type: DioExceptionType.connectionError,
      ),
    );
    final failedSwitch = await realRepo.loginWithBackend(
      demoToken: 'bad-token',
      displayName: 'User B',
    );
    expect(failedSwitch.isLeft(), isTrue);
    expect(realCache.readString('cuak_user_emergency_contact'), '+628999999999');
    expect(realCache.readJson('cuak_offline_queue'), isNotNull);

    // Successful direct switch via loginWithBackend without logout wipes stale caches.
    final expiresAt = DateTime.now().add(const Duration(hours: 2));
    when(
      () => dio.post<Map<String, dynamic>>(
        ApiEndpoints.mobileLogin,
        data: {'demo_token': 'token-b'},
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: ApiEndpoints.mobileLogin),
        statusCode: 200,
        data: {
          'payload': {
            'access_token': 'jwt-user-b',
            'expires_at': expiresAt.toIso8601String(),
          },
        },
      ),
    );

    final switchedB = await realRepo.loginWithBackend(
      demoToken: 'token-b',
      displayName: 'User B',
    );
    expect(switchedB.isRight(), isTrue);
    final sessionB = switchedB.toOption().toNullable()!;
    expect(sessionB.displayName, 'User B');
    expect(sessionB.emergencyContact, '');
    expect(realCache.readJson('cuak_offline_queue'), isNull);
    expect(realCache.readJson('cuak_important_places'), isNull);

    // User B updates profile, then direct switch via loginDemoPreview clears User B's contact.
    await realRepo.updateProfile(
      displayName: 'User B Edited',
      emergencyContact: '+628777777777',
    );
    final sessionC = await realRepo.loginDemoPreview(displayName: 'User C');
    expect(sessionC.displayName, 'User C');
    expect(sessionC.emergencyContact, '+6281227001122');
  });
}
