import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/notifications/notification_gateway.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_auth_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required Dio backendDio,
    required SecureStorageService secureStorage,
    required LocalCacheService localCache,
    required FirebaseAuthDataSource firebaseAuthDataSource,
    NotificationGateway? notificationGateway,
  })  : _dio = backendDio,
        _secureStorage = secureStorage,
        _localCache = localCache,
        _firebaseAuth = firebaseAuthDataSource,
        _notificationGateway = notificationGateway;

  final Dio _dio;
  final SecureStorageService _secureStorage;
  final LocalCacheService _localCache;
  final FirebaseAuthDataSource _firebaseAuth;
  final NotificationGateway? _notificationGateway;

  static const _kUserId = 'cuak_user_id';
  static const _kDisplayName = 'cuak_user_display_name';
  static const _kPhone = 'cuak_user_phone';
  static const _kEmergencyContact = 'cuak_user_emergency_contact';
  static const _kSharingMode = 'cuak_sharing_mode';
  static const _kLastFcmToken = 'cuak_last_fcm_token';
  bool _hasActiveSession = false;

  @override
  Future<AuthSession?> restoreSession() async {
    final token = await _secureStorage.readAccessToken();
    final expiry = await _secureStorage.readTokenExpiry();
    final mode = await _secureStorage.readSessionMode();
    if (token == null || token.isEmpty || expiry == null) {
      _hasActiveSession = false;
      return null;
    }
    if (DateTime.now().isAfter(expiry)) {
      _hasActiveSession = false;
      await _secureStorage.clearSession();
      return null;
    }
    _hasActiveSession = true;
    final isOfflinePreview = mode == 'offline_preview';
    var session = AuthSession(
      accessToken: token,
      expiresAt: expiry,
      isOfflinePreview: isOfflinePreview,
      userId: _localCache.readString(_kUserId) ?? '',
      displayName: _localCache.readString(_kDisplayName) ??
          (isOfflinePreview ? 'Budi Santoso' : 'Pengguna CUAK'),
      phoneE164: _localCache.readString(_kPhone),
      emergencyContact: _localCache.readString(_kEmergencyContact) ??
          (isOfflinePreview ? '+6281227001122' : ''),
      sharingMode: _localCache.readString(_kSharingMode) ?? 'always',
    );

    if (!isOfflinePreview) {
      final refreshed = await _tryFetchAndCacheProfile(
        accessToken: token,
        expiresAt: expiry,
        fallbackDisplayName: session.displayName,
        fallbackEmergencyContact: session.emergencyContact,
      );
      if (refreshed != null) {
        session = refreshed;
      }
      await _bestEffortRegisterDeviceToken();
    }

    return session;
  }

  @override
  Future<Either<Failure, AuthSession>> loginWithFirebaseEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final fbRes = await _firebaseAuth.signInWithEmail(
      email: email,
      password: password,
    );
    return fbRes.fold(
      Left.new,
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: (displayName != null && displayName.trim().isNotEmpty)
            ? displayName.trim()
            : fbUser.displayName,
      ),
    );
  }

  @override
  Future<Either<Failure, AuthSession>> registerWithFirebaseEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final fbRes = await _firebaseAuth.registerWithEmail(
      email: email,
      password: password,
      displayName: displayName,
    );
    return fbRes.fold(
      Left.new,
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: fbUser.displayName,
      ),
    );
  }

  @override
  Future<Either<Failure, AuthSession>> loginWithGoogle() async {
    final fbRes = await _firebaseAuth.signInWithGoogle();
    return fbRes.fold(
      Left.new,
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: fbUser.displayName,
      ),
    );
  }

  @override
  Future<Either<Failure, AuthSession>> loginWithBackend({
    String? firebaseIdToken,
    String? demoToken,
    String displayName = 'Budi Santoso',
  }) async {
    if ((firebaseIdToken == null || firebaseIdToken.isEmpty) &&
        (demoToken == null || demoToken.isEmpty)) {
      return const Left(
        ValidationFailure('Masukkan Firebase ID Token atau Demo Token.'),
      );
    }

    try {
      final body = <String, dynamic>{
        if (firebaseIdToken != null && firebaseIdToken.isNotEmpty)
          'id_token': firebaseIdToken.trim()
        else
          'demo_token': demoToken!.trim(),
      };

      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.mobileLogin,
        data: body,
      );
      final payload = res.data?['payload'] as Map<String, dynamic>?;
      final accessToken = payload?['access_token'] as String?;
      final expiresRaw = payload?['expires_at'] as String?;
      if (accessToken == null || expiresRaw == null) {
        return const Left(
          ServerFailure('Format respons login backend tidak sesuai kontrak.'),
        );
      }
      final expiresAt = DateTime.parse(expiresRaw);

      await _clearPreviousAccountCachesIfNeeded();
      await _secureStorage.saveSession(
        accessToken: accessToken,
        expiresAt: expiresAt,
        mode: 'live',
      );
      await _localCache.writeString(_kDisplayName, displayName);
      _hasActiveSession = true;

      final fetchedSession = await _tryFetchAndCacheProfile(
        accessToken: accessToken,
        expiresAt: expiresAt,
        fallbackDisplayName: displayName,
        fallbackEmergencyContact:
            _localCache.readString(_kEmergencyContact) ?? '',
      );

      await _bestEffortRegisterDeviceToken();

      return Right(
        fetchedSession ??
            AuthSession(
              accessToken: accessToken,
              expiresAt: expiresAt,
              isOfflinePreview: false,
              displayName: displayName,
              emergencyContact:
                  _localCache.readString(_kEmergencyContact) ?? '',
              sharingMode: _localCache.readString(_kSharingMode) ?? 'always',
            ),
      );
    } on DioException catch (e) {
      return Left(mapExceptionToFailure(mapDioException(e)));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<AuthSession> loginDemoPreview({required String displayName}) async {
    final expiresAt = DateTime.now().add(const Duration(days: 7));
    const token = 'cuak_demo_preview_session';
    await _clearPreviousAccountCachesIfNeeded();
    await _secureStorage.saveSession(
      accessToken: token,
      expiresAt: expiresAt,
      mode: 'offline_preview',
    );
    await _localCache.writeString(_kDisplayName, displayName);
    _hasActiveSession = true;
    return AuthSession(
      accessToken: token,
      expiresAt: expiresAt,
      isOfflinePreview: true,
      userId: 'u-budi',
      displayName: displayName,
      emergencyContact:
          _localCache.readString(_kEmergencyContact) ?? '+6281227001122',
      sharingMode: _localCache.readString(_kSharingMode) ?? 'always',
    );
  }

  @override
  Future<Either<Failure, AuthSession>> fetchMyProfile() async {
    final token = await _secureStorage.readAccessToken();
    final expiry = await _secureStorage.readTokenExpiry();
    final mode = await _secureStorage.readSessionMode();
    if (token == null || token.isEmpty || expiry == null) {
      return const Left(UnauthorizedFailure());
    }
    if (mode == 'offline_preview') {
      return Right(
        AuthSession(
          accessToken: token,
          expiresAt: expiry,
          isOfflinePreview: true,
          userId: _localCache.readString(_kUserId) ?? 'u-budi',
          displayName: _localCache.readString(_kDisplayName) ?? 'Budi Santoso',
          phoneE164: _localCache.readString(_kPhone),
          emergencyContact:
              _localCache.readString(_kEmergencyContact) ?? '+6281227001122',
          sharingMode: _localCache.readString(_kSharingMode) ?? 'always',
        ),
      );
    }
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
      final payload = res.data?['payload'] as Map<String, dynamic>?;
      if (payload == null) {
        return const Left(
          ServerFailure('Format respons profil backend tidak sesuai kontrak.'),
        );
      }
      final session = await _cacheAndBuildProfileSession(
        payload: payload,
        accessToken: token,
        expiresAt: expiry,
      );
      return Right(session);
    } on DioException catch (e) {
      return Left(mapExceptionToFailure(mapDioException(e)));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, AuthSession>> updateProfile({
    required String displayName,
    required String emergencyContact,
    String? sharingMode,
  }) async {
    final trimmedName = displayName.trim();
    final trimmedContact = emergencyContact.trim();
    final mode = await _secureStorage.readSessionMode();
    final token = await _secureStorage.readAccessToken() ?? '';
    final expiry = await _secureStorage.readTokenExpiry() ??
        DateTime.now().add(const Duration(hours: 1));
    final effectiveSharing =
        sharingMode ?? _localCache.readString(_kSharingMode) ?? 'always';

    if (mode == 'live') {
      try {
        final body = <String, dynamic>{
          if (trimmedName.isNotEmpty) 'display_name': trimmedName,
          'emergency_contact':
              trimmedContact.isEmpty ? null : trimmedContact,
          if (sharingMode != null) 'sharing_mode': sharingMode,
        };
        final res = await _dio.patch<Map<String, dynamic>>(
          ApiEndpoints.me,
          data: body,
        );
        final payload = res.data?['payload'] as Map<String, dynamic>?;
        if (payload == null) {
          return const Left(
            ServerFailure('Format respons pembaruan profil tidak sesuai.'),
          );
        }
        final updated = await _cacheAndBuildProfileSession(
          payload: payload,
          accessToken: token,
          expiresAt: expiry,
        );
        return Right(updated);
      } on DioException catch (e) {
        return Left(mapExceptionToFailure(mapDioException(e)));
      } catch (e) {
        return Left(mapExceptionToFailure(e));
      }
    }

    if (trimmedName.isNotEmpty) {
      await _localCache.writeString(_kDisplayName, trimmedName);
    }
    await _localCache.writeString(_kEmergencyContact, trimmedContact);
    if (sharingMode != null) {
      await _localCache.writeString(_kSharingMode, sharingMode);
    }

    return Right(
      AuthSession(
        accessToken: token,
        expiresAt: expiry,
        isOfflinePreview: mode == 'offline_preview',
        userId: _localCache.readString(_kUserId) ??
            (mode == 'offline_preview' ? 'u-budi' : ''),
        displayName: trimmedName.isNotEmpty
            ? trimmedName
            : (_localCache.readString(_kDisplayName) ?? 'Budi Santoso'),
        phoneE164: _localCache.readString(_kPhone),
        emergencyContact: trimmedContact,
        sharingMode: effectiveSharing,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> registerDeviceToken({String? token}) async {
    final mode = await _secureStorage.readSessionMode();
    if (mode == 'offline_preview') {
      return const Right(null);
    }
    final accessToken = await _secureStorage.readAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      return const Right(null);
    }

    var effectiveToken = token?.trim();
    if (effectiveToken == null || effectiveToken.isEmpty) {
      effectiveToken = _notificationGateway?.fcmToken?.trim();
    }
    if (effectiveToken == null || effectiveToken.isEmpty) {
      effectiveToken = (await _notificationGateway?.refreshFcmToken())?.trim();
    }
    if (effectiveToken == null || effectiveToken.isEmpty) {
      return const Right(null);
    }

    final platform = _notificationGateway?.platformName ?? 'android';
    try {
      await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.meDevices,
        data: {
          'token': effectiveToken,
          'platform': platform,
        },
      );
      await _localCache.writeString(_kLastFcmToken, effectiveToken);
      return const Right(null);
    } on DioException catch (e) {
      return Left(mapExceptionToFailure(mapDioException(e)));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<void> logout() async {
    _hasActiveSession = false;
    await _firebaseAuth.signOut();
    await _secureStorage.clearSession();
    await _localCache.clearUserCaches();
  }

  Future<AuthSession?> _tryFetchAndCacheProfile({
    required String accessToken,
    required DateTime expiresAt,
    required String fallbackDisplayName,
    required String fallbackEmergencyContact,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
      final payload = res.data?['payload'];
      if (payload is! Map<String, dynamic>) return null;
      return _cacheAndBuildProfileSession(
        payload: payload,
        accessToken: accessToken,
        expiresAt: expiresAt,
        fallbackDisplayName: fallbackDisplayName,
        fallbackEmergencyContact: fallbackEmergencyContact,
      );
    } catch (_) {
      return null;
    }
  }

  Future<AuthSession> _cacheAndBuildProfileSession({
    required Map<String, dynamic> payload,
    required String accessToken,
    required DateTime expiresAt,
    String? fallbackDisplayName,
    String? fallbackEmergencyContact,
  }) async {
    final userId = payload['id']?.toString() ?? '';
    final rawName = payload['display_name']?.toString().trim() ?? '';
    final displayName = rawName.isNotEmpty
        ? rawName
        : (fallbackDisplayName ??
            _localCache.readString(_kDisplayName) ??
            'Pengguna CUAK');
    final phoneE164 = payload['phone_e164']?.toString();
    final emergencyContact = payload['emergency_contact']?.toString() ??
        (payload.containsKey('emergency_contact')
            ? ''
            : (fallbackEmergencyContact ?? ''));
    final sharingMode = payload['sharing_mode']?.toString() ?? 'always';

    if (userId.isNotEmpty) {
      await _localCache.writeString(_kUserId, userId);
    }
    await _localCache.writeString(_kDisplayName, displayName);
    if (phoneE164 != null && phoneE164.isNotEmpty) {
      await _localCache.writeString(_kPhone, phoneE164);
    } else {
      await _localCache.remove(_kPhone);
    }
    await _localCache.writeString(_kEmergencyContact, emergencyContact);
    await _localCache.writeString(_kSharingMode, sharingMode);

    return AuthSession(
      accessToken: accessToken,
      expiresAt: expiresAt,
      isOfflinePreview: false,
      userId: userId,
      displayName: displayName,
      phoneE164: phoneE164,
      emergencyContact: emergencyContact,
      sharingMode: sharingMode,
    );
  }

  Future<void> _bestEffortRegisterDeviceToken() async {
    try {
      await registerDeviceToken();
    } catch (_) {
      // Registrasi FCM bersifat best-effort agar cold start/login tidak gagal.
    }
  }

  Future<void> _clearPreviousAccountCachesIfNeeded() async {
    final hadCachedProfile = _localCache.readString(_kUserId) != null ||
        _localCache.readString(_kDisplayName) != null ||
        _localCache.readString(_kEmergencyContact) != null ||
        _localCache.readString(_kSharingMode) != null;
    if (_hasActiveSession || hadCachedProfile) {
      await _localCache.clearUserCaches();
    }
  }
}
