import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppConfig {
  const AppConfig._();

  static final Map<String, String> _dotEnv = <String, String>{};

  /// Memuat file `.env` dari Flutter asset bundle (bila tersedia).
  /// Nilai dari `--dart-define` / `--dart-define-from-file` tetap diprioritaskan.
  static Future<void> loadEnv({String assetPath = '.env'}) async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      _dotEnv
        ..clear()
        ..addAll(parseDotEnv(raw));
    } catch (_) {
      // Aman diabaikan bila `.env` tidak dibundle (mis. di unit test atau CI).
    }
  }

  /// Hanya untuk pengujian unit agar bisa menyuntikkan nilai `.env` tanpa asset bundle.
  @visibleForTesting
  static void setEnvForTesting(Map<String, String> values) {
    _dotEnv
      ..clear()
      ..addAll(values);
  }

  static Map<String, String> parseDotEnv(String raw) {
    final normalized = raw.startsWith('\uFEFF') ? raw.substring(1) : raw;
    final result = <String, String>{};
    for (final rawLine in normalized.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('export ')) {
        line = line.substring(7).trim();
      }
      final eqIndex = line.indexOf('=');
      if (eqIndex <= 0) continue;
      final key = line.substring(0, eqIndex).trim();
      var value = line.substring(eqIndex + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      } else {
        final commentIdx = value.indexOf(' #');
        if (commentIdx != -1) {
          value = value.substring(0, commentIdx).trim();
        }
      }
      if (key.isNotEmpty) {
        result[key] = value;
      }
    }
    return result;
  }

  static String _resolve(
    String key,
    String compileTimeValue, {
    String defaultValue = '',
  }) {
    final fromDefine = compileTimeValue.trim();
    if (fromDefine.isNotEmpty) return fromDefine;
    final fromDotEnv = _dotEnv[key]?.trim() ?? '';
    if (fromDotEnv.isNotEmpty) return fromDotEnv;
    return defaultValue;
  }

  static const String _backendApiUrlDefine = String.fromEnvironment(
    'BACKEND_API_URL',
  );
  static const String _magmaPublicBaseUrlDefine = String.fromEnvironment(
    'MAGMA_PUBLIC_BASE_URL',
  );
  static const String _magmaProxyBaseUrlDefine = String.fromEnvironment(
    'MAGMA_PROXY_BASE_URL',
  );
  static const String _demoMobileTokenDefine = String.fromEnvironment(
    'DEMO_MOBILE_TOKEN',
  );
  static const String _firebaseProjectIdDefine = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String _firebaseApiKeyDefine = String.fromEnvironment(
    'FIREBASE_API_KEY',
  );
  static const String _firebaseAppIdDefine = String.fromEnvironment(
    'FIREBASE_APP_ID',
  );
  static const String _firebaseMessagingSenderIdDefine = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _cartoApiKeyDefine = String.fromEnvironment(
    'CARTO_API_KEY',
  );

  /// Base URL Backend Find My CUAK (Go Fiber v3).
  /// Override via `--dart-define=BACKEND_API_URL=...` atau `.env`.
  static String get backendApiUrl => _resolve(
        'BACKEND_API_URL',
        _backendApiUrlDefine,
        defaultValue: 'https://dolpin-fourthree.bccdev.id',
      );

  /// Base URL MAGMA Indonesia publik (tanpa token: my-location & WMS).
  static String get magmaPublicBaseUrl => _resolve(
        'MAGMA_PUBLIC_BASE_URL',
        _magmaPublicBaseUrlDefine,
        defaultValue: 'https://vsi.esdm.go.id/data/api',
      );

  /// Base URL proxy MAGMA ber-token (bisa diarahkan ke BE proxy atau FE BFF /api/magma).
  static String get magmaProxyBaseUrl => _resolve(
        'MAGMA_PROXY_BASE_URL',
        _magmaProxyBaseUrlDefine,
      );

  /// Token demo untuk pengembangan (APP_ENV=development & DEMO_MODE=true di BE).
  static String get demoMobileToken => _resolve(
        'DEMO_MOBILE_TOKEN',
        _demoMobileTokenDefine,
      );

  // ================= FIREBASE CONFIG (PROJECT: find-my-cuak) =================
  static String get firebaseProjectId => _resolve(
        'FIREBASE_PROJECT_ID',
        _firebaseProjectIdDefine,
        defaultValue: 'find-my-cuak',
      );
  static String get firebaseApiKey => _resolve(
        'FIREBASE_API_KEY',
        _firebaseApiKeyDefine,
      );
  static String get firebaseAppId => _resolve(
        'FIREBASE_APP_ID',
        _firebaseAppIdDefine,
      );
  static String get firebaseMessagingSenderId => _resolve(
        'FIREBASE_MESSAGING_SENDER_ID',
        _firebaseMessagingSenderIdDefine,
      );

  static bool get hasExplicitFirebaseOptions =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseMessagingSenderId.isNotEmpty;

  // ================= MAP CONFIG (IDENTIK DENGAN WEB CONSOLE `fahmiy`) =================
  static String get cartoApiKey => _resolve(
        'CARTO_API_KEY',
        _cartoApiKeyDefine,
      );

  static const String cartoPositronUrl =
      'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png';

  static String get cartoPositronTileUrl => cartoApiKey.isNotEmpty
      ? '$cartoPositronUrl?key=${Uri.encodeQueryComponent(cartoApiKey)}'
      : cartoPositronUrl;
  static const List<String> cartoSubdomains = ['a', 'b', 'c', 'd'];
  static const String cartoAttribution =
      '© OpenStreetMap contributors © CARTO';

  static const String vsiWmsEndpoint =
      'https://vsi.esdm.go.id/data/api/public/geohazard/map-layer/wms';
  static const String vsiWmsAttribution =
      'Badan Geologi / PVMBG ESDM (WMS Langsung)';

  static const double defaultCenterLat = -7.755;
  static const double defaultCenterLng = 110.385;
  static const double defaultZoom = 11.0;

  /// Ambang waktu anggota dianggap offline (PRD FR-02.1: 30 menit).
  static const Duration offlineThreshold = Duration(minutes: 30);

  /// TTL cache geohazard /my-location (PRD FR-03.3: 6 jam).
  static const Duration geohazardCacheTtl = Duration(hours: 6);
}

class VsiWmsLayerSpec {
  const VsiWmsLayerSpec({
    required this.id,
    required this.qualifiedName,
    required this.label,
    required this.category,
    this.defaultEnabled = false,
  });

  final String id;
  final String qualifiedName;
  final String label;
  final String category;
  final bool defaultEnabled;
}

const List<VsiWmsLayerSpec> kVsiWmsCatalog = [
  VsiWmsLayerSpec(
    id: 'pmbgi:krb_tsunami_indonesia',
    qualifiedName: 'pmbgi:krb_tsunami_indonesia',
    label: 'KRB Tsunami Indonesia (PVMBG / VSI)',
    category: 'tsunami',
    defaultEnabled: true,
  ),
  VsiWmsLayerSpec(
    id: 'stakeholder_pvmbg:Jabar_Zonasi',
    qualifiedName: 'stakeholder_pvmbg:Jabar_Zonasi',
    label: 'Zonasi Bahaya Jawa Barat (PVMBG / VSI)',
    category: 'volcano',
    defaultEnabled: false,
  ),
];
