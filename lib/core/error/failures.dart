sealed class Failure {
  const Failure(this.message);
  final String message;
}

class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'Koneksi internet tidak stabil. Data offline tetap ditampilkan.',
  ]);
}

class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'Server sedang mengalami gangguan. Coba beberapa saat lagi.',
  ]);
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([
    super.message = 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
  ]);
}

class ForbiddenFailure extends Failure {
  const ForbiddenFailure([
    super.message = 'Anda tidak memiliki izin untuk melakukan aksi ini.',
  ]);
}

class ConflictFailure extends Failure {
  const ConflictFailure([
    super.message = 'Data bertentangan dengan kondisi saat ini.',
  ]);
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

class RateLimitFailure extends Failure {
  const RateLimitFailure([
    super.message = 'Terlalu banyak percobaan. Tunggu sejenak lalu coba lagi.',
  ]);
}

class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Data lokal belum tersedia.']);
}

class LocationFailure extends Failure {
  const LocationFailure([
    super.message = 'Izin lokasi belum diaktifkan atau GPS sedang mati.',
  ]);
}

class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Terjadi kesalahan yang tidak terduga.']);
}
