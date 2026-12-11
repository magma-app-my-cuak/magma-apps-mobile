import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'cuak_access_token';
  static const _kTokenExpiry = 'cuak_token_expiry';
  static const _kSessionMode = 'cuak_session_mode'; // live | offline_preview

  Future<void> saveSession({
    required String accessToken,
    required DateTime expiresAt,
    required String mode,
  }) async {
    await _storage.write(key: _kAccessToken, value: accessToken);
    await _storage.write(key: _kTokenExpiry, value: expiresAt.toIso8601String());
    await _storage.write(key: _kSessionMode, value: mode);
  }

  Future<String?> readAccessToken() => _storage.read(key: _kAccessToken);

  Future<DateTime?> readTokenExpiry() async {
    final raw = await _storage.read(key: _kTokenExpiry);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<String?> readSessionMode() => _storage.read(key: _kSessionMode);

  Future<void> clearSession() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kTokenExpiry);
    await _storage.delete(key: _kSessionMode);
  }
}

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);
