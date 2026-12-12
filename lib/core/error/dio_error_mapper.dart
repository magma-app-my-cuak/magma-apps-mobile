import 'package:dio/dio.dart';
import 'exceptions.dart';
import 'failures.dart';

AppException mapDioException(DioException error) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return const NetworkException(
        'Koneksi internet terganggu atau timeout. Cek sinyal Anda.',
      );
    case DioExceptionType.badResponse:
      final status = error.response?.statusCode ?? 500;
      final serverMsg = _extractServerMessage(error.response?.data);
      if (status == 401) {
        return UnauthorizedException(
          serverMsg ?? 'Sesi berakhir. Silakan masuk kembali.',
        );
      }
      if (status == 403) {
        return ForbiddenException(
          serverMsg ?? 'Anda tidak memiliki izin untuk melakukan aksi ini.',
        );
      }
      if (status == 409) {
        return ConflictException(
          serverMsg ?? 'Terjadi konflik data dengan kondisi saat ini.',
        );
      }
      if (status == 400 || status == 422) {
        return ValidationException(
          serverMsg ?? 'Data yang dikirim tidak valid.',
          statusCode: status,
        );
      }
      if (status == 429) {
        return RateLimitException(
          serverMsg ?? 'Terlalu banyak permintaan. Coba beberapa saat lagi.',
        );
      }
      return ServerException(
        serverMsg ?? 'Layanan sedang mengalami gangguan ($status).',
        statusCode: status,
      );
    case DioExceptionType.cancel:
      return const NetworkException('Permintaan dibatalkan.');
    case DioExceptionType.badCertificate:
      return const ServerException('Sertifikat keamanan server tidak valid.');
    case DioExceptionType.unknown:
    default:
      return const NetworkException('Gagal menghubungi server.');
  }
}

Failure mapExceptionToFailure(Object error) {
  if (error is NetworkException) return NetworkFailure(error.message);
  if (error is UnauthorizedException) return UnauthorizedFailure(error.message);
  if (error is ForbiddenException) return ForbiddenFailure(error.message);
  if (error is ConflictException) return ConflictFailure(error.message);
  if (error is ValidationException) return ValidationFailure(error.message);
  if (error is RateLimitException) return RateLimitFailure(error.message);
  if (error is ServerException) return ServerFailure(error.message);
  if (error is CacheException) return CacheFailure(error.message);
  if (error is DioException) return mapExceptionToFailure(mapDioException(error));
  return const UnknownFailure();
}

String? _extractServerMessage(dynamic data) {
  if (data is Map<String, dynamic>) {
    // Format envelope BE Find My CUAK: { request_id, payload: { error: { code, message } } }
    final payload = data['payload'];
    if (payload is Map<String, dynamic>) {
      final err = payload['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        return err['message'] as String;
      }
    }
    if (data['message'] is String) return data['message'] as String;
  }
  return null;
}
