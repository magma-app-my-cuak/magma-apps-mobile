import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan cache lokal non-sensitif (antrean offline, cache geohazard, lokasi penting, preferensi).
class LocalCacheService {
  LocalCacheService(this._prefs);
  final SharedPreferences _prefs;

  Future<void> writeJson(String key, Object value) async {
    await _prefs.setString(key, jsonEncode(value));
  }

  dynamic readJson(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeString(String key, String value) =>
      _prefs.setString(key, value);

  String? readString(String key) => _prefs.getString(key);

  Future<void> writeBool(String key, bool value) => _prefs.setBool(key, value);

  bool readBool(String key, {bool defaultValue = false}) =>
      _prefs.getBool(key) ?? defaultValue;

  Future<void> remove(String key) => _prefs.remove(key);

  Future<void> clearUserCaches() async {
    const keysToRemove = [
      'cuak_cached_members',
      'cuak_cached_groups',
      'cuak_offline_queue',
      'cuak_timeline_events',
      'cuak_geohazard_cache',
      'cuak_important_places',
      'cuak_sharing_mode',
      'cuak_user_id',
      'cuak_user_display_name',
      'cuak_user_phone',
      'cuak_user_emergency_contact',
      'cuak_last_fcm_token',
    ];
    for (final k in keysToRemove) {
      await _prefs.remove(k);
    }
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

final localCacheProvider = Provider<LocalCacheService>((ref) {
  return LocalCacheService(ref.watch(sharedPreferencesProvider));
});
