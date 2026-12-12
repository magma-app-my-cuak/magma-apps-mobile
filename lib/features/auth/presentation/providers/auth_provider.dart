import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../core/notifications/notification_gateway.dart';
import '../../domain/entities/auth_session.dart';

class AuthController extends AsyncNotifier<AuthSession?> {
  bool _isLoggingOut = false;

  @override
  Future<AuthSession?> build() async {
    _isLoggingOut = false;
    final notifGateway = ref.read(notificationGatewayProvider);
    final tokenSub = notifGateway.onTokenRefresh.listen((newToken) {
      if (_isLoggingOut) return;
      final current = state.valueOrNull;
      if (current != null &&
          !current.isOfflinePreview &&
          newToken.trim().isNotEmpty) {
        unawaited(
          ref
              .read(authRepositoryProvider)
              .registerDeviceToken(token: newToken),
        );
      }
    });
    ref.onDispose(tokenSub.cancel);

    return ref.read(authRepositoryProvider).restoreSession();
  }

  /// Login Email & Password ke Firebase (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> loginWithFirebaseEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = const AsyncLoading();
    final res = await ref.read(authRepositoryProvider).loginWithFirebaseEmail(
          email: email,
          password: password,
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

  /// Daftar akun baru di Firebase (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> registerWithFirebaseEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = const AsyncLoading();
    final res =
        await ref.read(authRepositoryProvider).registerWithFirebaseEmail(
              email: email,
              password: password,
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

  /// Login Google via Firebase Auth (`find-my-cuak`) lalu tukar `id_token` ke JWT BE (`POST /api/v1/auth/login`).
  Future<String?> loginWithGoogle() async {
    state = const AsyncLoading();
    final res = await ref.read(authRepositoryProvider).loginWithGoogle();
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

  Future<String?> updateProfile({
    required String displayName,
    required String emergencyContact,
    String? sharingMode,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return 'Sesi login tidak ditemukan.';
    final res = await ref.read(authRepositoryProvider).updateProfile(
          displayName: displayName,
          emergencyContact: emergencyContact,
          sharingMode: sharingMode,
        );
    return res.fold(
      (failure) => failure.message,
      (updated) {
        state = AsyncData(updated);
        return null;
      },
    );
  }

  Future<void> logout() async {
    _isLoggingOut = true;
    try {
      await ref.read(authRepositoryProvider).logout();
      state = const AsyncData(null);
    } finally {
      _isLoggingOut = false;
    }
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

final notificationTapStreamProvider = StreamProvider<NotificationTapPayload>((
  ref,
) {
  return ref.watch(notificationGatewayProvider).onNotificationTap;
});

final initialNotificationTapProvider =
    FutureProvider<NotificationTapPayload?>((ref) {
  return ref.read(notificationGatewayProvider).getInitialTap();
});
