import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/firebase_auth_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_session.dart';

class AuthController extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() async {
    return ref.read(authRepositoryProvider).restoreSession();
  }

  /// Login Email & Password ke Firebase (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> loginWithFirebaseEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = const AsyncLoading();
    final fbRes = await ref.read(firebaseAuthDataSourceProvider).signInWithEmail(
          email: email,
          password: password,
        );

    return fbRes.fold(
      (failure) {
        state = const AsyncData(null);
        return failure.message;
      },
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: (displayName != null && displayName.trim().isNotEmpty)
            ? displayName.trim()
            : fbUser.displayName,
      ),
    );
  }

  /// Daftar akun baru di Firebase (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> registerWithFirebaseEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = const AsyncLoading();
    final fbRes =
        await ref.read(firebaseAuthDataSourceProvider).registerWithEmail(
              email: email,
              password: password,
              displayName: displayName,
            );

    return fbRes.fold(
      (failure) {
        state = const AsyncData(null);
        return failure.message;
      },
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: fbUser.displayName,
      ),
    );
  }

  /// Login Google via Firebase Auth (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> loginWithGoogle() async {
    state = const AsyncLoading();
    final fbRes = await ref.read(firebaseAuthDataSourceProvider).signInWithGoogle();

    return fbRes.fold(
      (failure) {
        state = const AsyncData(null);
        return failure.message;
      },
      (fbUser) => loginWithBackend(
        firebaseIdToken: fbUser.idToken,
        displayName: fbUser.displayName,
      ),
    );
  }

  Future<String?> loginWithBackend({
    String? firebaseIdToken,
    String? demoToken,
    String displayName = 'Budi Santoso',
  }) async {
    state = const AsyncLoading();
    final res = await ref.read(authRepositoryProvider).loginWithBackend(
          firebaseIdToken: firebaseIdToken,
          demoToken: demoToken,
          displayName: displayName,
        );
    return res.fold(
      (failure) {
        state = const AsyncData(null);
        return failure.message;
      },
      (session) {
        state = AsyncData(session);
        return null;
      },
    );
  }

  Future<void> loginDemoPreview({required String displayName}) async {
    state = const AsyncLoading();
    final session = await ref
        .read(authRepositoryProvider)
        .loginDemoPreview(displayName: displayName);
    state = AsyncData(session);
  }

  Future<void> updateProfile({
    required String displayName,
    required String emergencyContact,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    await ref.read(authRepositoryProvider).updateProfile(
          displayName: displayName,
          emergencyContact: emergencyContact,
        );
    state = AsyncData(
      current.copyWith(
        displayName: displayName.trim(),
        emergencyContact: emergencyContact.trim(),
      ),
    );
  }

  Future<void> logout() async {
    await ref.read(firebaseAuthDataSourceProvider).signOut();
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);
