import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required Dio backendDio,
    required SecureStorageService secureStorage,
    required LocalCacheService localCache,
  })  : _dio = backendDio,
        _secureStorage = secureStorage,
        _localCache = localCache;

  final Dio _dio;
  final SecureStorageService _secureStorage;
  final LocalCacheService _localCache;

  static const _kDisplayName = 'cuak_user_display_name';
  static const _kEmergencyContact = 'cuak_user_emergency_contact';

  @override
  Future<AuthSession?> restoreSession() async {
    final token = await _secureStorage.readAccessToken();
    final expiry = await _secureStorage.readTokenExpiry();
    final mode = await _secureStorage.readSessionMode();
    if (token == null || token.isEmpty || expiry == null) return null;
    if (DateTime.now().isAfter(expiry)) {
      await _secureStorage.clearSession();
      return null;
    }
    return AuthSession(
      accessToken: token,
      expiresAt: expiry,
      isOfflinePreview: mode == 'offline_preview',
      displayName: _localCache.readString(_kDisplayName) ?? 'Budi Santoso',
      emergencyContact:
          _localCache.readString(_kEmergencyContact) ?? '+6281227001122',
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

      await _secureStorage.saveSession(
        accessToken: accessToken,
        expiresAt: expiresAt,
        mode: 'live',
      );
      await _localCache.writeString(_kDisplayName, displayName);

      return Right(
        AuthSession(
          accessToken: accessToken,
          expiresAt: expiresAt,
          isOfflinePreview: false,
          displayName: displayName,
          emergencyContact:
              _localCache.readString(_kEmergencyContact) ?? '+6281227001122',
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
    await _secureStorage.saveSession(
      accessToken: token,
      expiresAt: expiresAt,
      mode: 'offline_preview',
    );
    await _localCache.writeString(_kDisplayName, displayName);
    return AuthSession(
      accessToken: token,
      expiresAt: expiresAt,
      isOfflinePreview: true,
      displayName: displayName,
      emergencyContact:
          _localCache.readString(_kEmergencyContact) ?? '+6281227001122',
    );
  }

  @override
  Future<void> updateProfile({
    required String displayName,
    required String emergencyContact,
  }) async {
    await _localCache.writeString(_kDisplayName, displayName.trim());
    await _localCache.writeString(_kEmergencyContact, emergencyContact.trim());
  }

  @override
  Future<void> logout() async {
    await _secureStorage.clearSession();
    await _localCache.clearUserCaches();
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    backendDio: ref.watch(backendDioProvider),
    secureStorage: ref.watch(secureStorageProvider),
    localCache: ref.watch(localCacheProvider),
  );
});
