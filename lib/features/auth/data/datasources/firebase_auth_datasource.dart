import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';

class FirebaseAuthResult {
  const FirebaseAuthResult({
    required this.idToken,
    required this.uid,
    required this.displayName,
  });

  final String idToken;
  final String uid;
  final String displayName;
}

class FirebaseAuthDataSource {
  Future<Either<Failure, FirebaseAuthResult>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!FirebaseBootstrap.isReady) {
      return const Left(
        ValidationFailure(
          'Konfigurasi Firebase belum dipasang. Letakkan google-services.json dari project "${AppConfig.firebaseProjectId}" (package: id.cuak.find_my_cuak) di android/app/google-services.json lalu rebuild.',
        ),
      );
    }

    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      final token = await user?.getIdToken(true);
      if (user == null || token == null || token.isEmpty) {
        return const Left(
          UnauthorizedFailure('Gagal mengambil Firebase ID Token.'),
        );
      }
      return Right(
        FirebaseAuthResult(
          idToken: token,
          uid: user.uid,
          displayName: user.displayName ?? email.split('@').first,
        ),
      );
    } on FirebaseAuthException catch (e) {
      return Left(ValidationFailure(_mapFirebaseError(e.code)));
    } catch (_) {
      return const Left(UnknownFailure('Gagal masuk dengan Firebase Auth.'));
    }
  }

  Future<Either<Failure, FirebaseAuthResult>> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (!FirebaseBootstrap.isReady) {
      return const Left(
        ValidationFailure(
          'Konfigurasi Firebase belum dipasang. Letakkan google-services.json dari project "${AppConfig.firebaseProjectId}" (package: id.cuak.find_my_cuak) di android/app/google-services.json lalu rebuild.',
        ),
      );
    }

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null && displayName.trim().isNotEmpty) {
        await user.updateDisplayName(displayName.trim());
      }
      final token = await user?.getIdToken(true);
      if (user == null || token == null || token.isEmpty) {
        return const Left(
          UnauthorizedFailure('Gagal mengambil Firebase ID Token setelah daftar.'),
        );
      }
      return Right(
        FirebaseAuthResult(
          idToken: token,
          uid: user.uid,
          displayName: displayName.trim().isNotEmpty
              ? displayName.trim()
              : email.split('@').first,
        ),
      );
    } on FirebaseAuthException catch (e) {
      return Left(ValidationFailure(_mapFirebaseError(e.code)));
    } catch (_) {
      return const Left(UnknownFailure('Gagal mendaftar akun Firebase.'));
    }
  }

  Future<Either<Failure, FirebaseAuthResult>> signInWithGoogle() async {
    if (!FirebaseBootstrap.isReady) {
      return const Left(
        ValidationFailure(
          'Konfigurasi Firebase belum dipasang. Letakkan google-services.json dari project "${AppConfig.firebaseProjectId}" di android/app/google-services.json lalu rebuild.',
        ),
      );
    }

    try {
      final googleSignIn = GoogleSignIn();
      final account = await googleSignIn.signIn();
      if (account == null) {
        return const Left(ValidationFailure('Login Google dibatalkan.'));
      }

      final googleAuth = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCred = await FirebaseAuth.instance.signInWithCredential(credential);
      final user = userCred.user;
      final firebaseIdToken = await user?.getIdToken(true);
      if (user == null || firebaseIdToken == null || firebaseIdToken.isEmpty) {
        return const Left(
          UnauthorizedFailure('Gagal mengambil Firebase ID Token dari akun Google.'),
        );
      }

      return Right(
        FirebaseAuthResult(
          idToken: firebaseIdToken,
          uid: user.uid,
          displayName: user.displayName ??
              account.displayName ??
              account.email.split('@').first,
        ),
      );
    } on FirebaseAuthException catch (e) {
      return Left(ValidationFailure(_mapFirebaseError(e.code)));
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('ApiException: 10')) {
        return const Left(
          ValidationFailure(
            'Google Sign-In belum cocok (ApiException: 10). Pastikan SHA-1 sudah ditambahkan di Firebase Console & google-services.json sudah diunduh ulang.',
          ),
        );
      }
      return const Left(UnknownFailure('Gagal masuk dengan akun Google.'));
    }
  }

  Future<void> signOut() async {
    if (!FirebaseBootstrap.isReady) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }

  String _mapFirebaseError(String code) => switch (code) {
        'invalid-email' => 'Format alamat email tidak valid.',
        'user-disabled' => 'Akun ini telah dinonaktifkan.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Email atau kata sandi salah.',
        'email-already-in-use' => 'Email ini sudah terdaftar. Silakan masuk.',
        'weak-password' => 'Kata sandi terlalu lemah (minimal 6 karakter).',
        'network-request-failed' =>
          'Tidak ada koneksi internet untuk menghubungi Firebase.',
        'too-many-requests' => 'Terlalu banyak percobaan. Tunggu sebentar.',
        _ => 'Autentikasi Firebase gagal ($code).',
      };
}

final firebaseAuthDataSourceProvider = Provider<FirebaseAuthDataSource>(
  (ref) => FirebaseAuthDataSource(),
);
