import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failures.dart';
import '../entities/auth_session.dart';

abstract class AuthRepository {
  Future<AuthSession?> restoreSession();

  /// Login ke BE Find My CUAK: POST /api/v1/auth/login dengan Firebase ID token atau demo token.
  Future<Either<Failure, AuthSession>> loginWithBackend({
    String? firebaseIdToken,
    String? demoToken,
    String displayName = 'Budi Santoso',
  });

  /// Masuk mode demo lokal (tetap memanggil API MAGMA publik /my-location & peta CARTO/WMS asli).
  Future<AuthSession> loginDemoPreview({required String displayName});

  Future<void> updateProfile({
    required String displayName,
    required String emergencyContact,
  });

  Future<void> logout();
}
