class AppException implements Exception {
  const AppException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => 'AppException($statusCode): $message';
}

class NetworkException extends AppException {
  const NetworkException([super.message = 'Tidak dapat terhubung ke jaringan.']);
}

class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode});
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([super.message = 'Sesi berakhir. Silakan masuk kembali.'])
      : super(statusCode: 401);
}

class ValidationException extends AppException {
  const ValidationException(super.message) : super(statusCode: 422);
}

class RateLimitException extends AppException {
  const RateLimitException([super.message = 'Terlalu banyak permintaan. Coba sebentar lagi.'])
      : super(statusCode: 429);
}

class CacheException extends AppException {
  const CacheException([super.message = 'Gagal membaca penyimpanan lokal.']);
}
