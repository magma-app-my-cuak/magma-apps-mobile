import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../firebase/firebase_bootstrap.dart';
import '../storage/secure_storage_service.dart';
import 'api_endpoints.dart';

/// Interceptor auth untuk menempelkan Bearer JWT CUAK dari flutter_secure_storage.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._secureStorage);
  final SecureStorageService _secureStorage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _secureStorage.readAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Retry dengan exponential backoff hanya untuk GET atau mutasi yang membawa Idempotency-Key (PRD 9.5).
class SafeRetryInterceptor extends Interceptor {
  SafeRetryInterceptor(this._dio, {this.maxRetries = 2});
  final Dio _dio;
  final int maxRetries;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final req = err.requestOptions;
    final attempt = (req.extra['retry_attempt'] as int?) ?? 0;
    final isIdempotent = req.method.toUpperCase() == 'GET' ||
        req.headers.containsKey('Idempotency-Key');

    final status = err.response?.statusCode;
    final isRetryableStatus = status == null ||
        status == 408 ||
        status == 429 ||
        (status >= 500 && status < 600);

    if (isIdempotent && isRetryableStatus && attempt < maxRetries) {
      req.extra['retry_attempt'] = attempt + 1;
      await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      try {
        final response = await _dio.fetch<dynamic>(req);
        return handler.resolve(response);
      } catch (e) {
        if (e is DioException) {
          return handler.next(e);
        }
      }
    }
    handler.next(err);
  }
}

/// Logging hanya di debug mode, menyembunyikan token dan koordinat sensitif (PRD 9.5 & 13).
class RedactedLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint('[HTTP] ${options.method} ${options.path}');
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[HTTP ERR] ${err.requestOptions.method} ${err.requestOptions.path} -> ${err.response?.statusCode ?? err.type.name}',
      );
    }
    handler.next(err);
  }
}

/// Interceptor refresh otomatis (single-flight) saat JWT BE 1 jam kedaluwarsa (PRD FR-00 AC & 9.5).
/// Mengambil ulang Firebase ID token lalu menukarnya ke POST /api/v1/auth/login tanpa logout user.
class FirebaseJwtRefreshInterceptor extends Interceptor {
  FirebaseJwtRefreshInterceptor(this._dio, this._secureStorage);
  final Dio _dio;
  final SecureStorageService _secureStorage;
  Future<String?>? _refreshing;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final req = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    final alreadyRetried = req.extra['jwt_refreshed'] == true;
    final isLoginCall = req.path.contains(ApiEndpoints.mobileLogin);

    if (is401 && !alreadyRetried && !isLoginCall && FirebaseBootstrap.isReady) {
      final mode = await _secureStorage.readSessionMode();
      if (mode == 'live') {
        _refreshing ??= _refreshCuakJwt();
        final newToken = await _refreshing;
        _refreshing = null;

        if (newToken != null && newToken.isNotEmpty) {
          req.extra['jwt_refreshed'] = true;
          req.headers['Authorization'] = 'Bearer $newToken';
          try {
            final res = await _dio.fetch<dynamic>(req);
            return handler.resolve(res);
          } catch (retryErr) {
            if (retryErr is DioException) return handler.next(retryErr);
          }
        }
      }
    }
    handler.next(err);
  }

  Future<String?> _refreshCuakJwt() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final fbIdToken = await user?.getIdToken(true);
      if (fbIdToken == null || fbIdToken.isEmpty) return null;

      final freshDio = Dio(
        BaseOptions(
          baseUrl: AppConfig.backendApiUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final res = await freshDio.post<Map<String, dynamic>>(
        ApiEndpoints.mobileLogin,
        data: {'id_token': fbIdToken},
      );
      final payload = res.data?['payload'] as Map<String, dynamic>?;
      final accessToken = payload?['access_token'] as String?;
      final expiresRaw = payload?['expires_at'] as String?;
      if (accessToken == null || expiresRaw == null) return null;

      await _secureStorage.saveSession(
        accessToken: accessToken,
        expiresAt: DateTime.parse(expiresRaw),
        mode: 'live',
      );
      return accessToken;
    } catch (_) {
      return null;
    }
  }
}

final backendDioProvider = Provider<Dio>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.backendApiUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );
  dio.interceptors.addAll([
    AuthInterceptor(storage),
    FirebaseJwtRefreshInterceptor(dio, storage),
    SafeRetryInterceptor(dio),
    RedactedLogInterceptor(),
  ]);
  return dio;
});

final magmaPublicDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.magmaPublicBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.addAll([
    SafeRetryInterceptor(dio),
    RedactedLogInterceptor(),
  ]);
  return dio;
});

final magmaProxyDioProvider = Provider<Dio?>((ref) {
  if (AppConfig.magmaProxyBaseUrl.isEmpty) return null;
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.magmaProxyBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.addAll([
    SafeRetryInterceptor(dio),
    RedactedLogInterceptor(),
  ]);
  return dio;
});
