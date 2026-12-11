import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';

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
