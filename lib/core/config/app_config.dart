class AppConfig {
  const AppConfig._();

  /// Base URL Backend Find My CUAK (Go Fiber v3).
  /// Override via: --dart-define=BACKEND_API_URL=http://10.0.2.2:8080
  static const String backendApiUrl = String.fromEnvironment(
    'BACKEND_API_URL',
    defaultValue: 'https://dolpin-fourthree.bccdev.id',
  );

  /// Base URL MAGMA Indonesia publik (tanpa token: my-location & WMS).
  static const String magmaPublicBaseUrl = String.fromEnvironment(
    'MAGMA_PUBLIC_BASE_URL',
    defaultValue: 'https://vsi.esdm.go.id/data/api',
  );

  /// Base URL proxy MAGMA ber-token (bisa diarahkan ke BE proxy atau FE BFF /api/magma).
  static const String magmaProxyBaseUrl = String.fromEnvironment(
    'MAGMA_PROXY_BASE_URL',
    defaultValue: '',
  );

  /// Token demo untuk pengembangan (APP_ENV=development & DEMO_MODE=true di BE).
  static const String demoMobileToken = String.fromEnvironment(
    'DEMO_MOBILE_TOKEN',
    defaultValue: '',
  );

  // ================= FIREBASE CONFIG (PROJECT: find-my-cuak) =================
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'find-my-cuak',
  );
  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: '',
  );
  static const String firebaseAppId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '',
  );
  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '',
  );

  static bool get hasExplicitFirebaseOptions =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseMessagingSenderId.isNotEmpty;

  // ================= MAP CONFIG (IDENTIK DENGAN WEB CONSOLE `fahmiy`) =================
  static const String cartoApiKey = String.fromEnvironment(
    'CARTO_API_KEY',
    defaultValue: '',
  );

  static const String cartoPositronUrl =
      'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png';

  static String get cartoPositronTileUrl => cartoApiKey.isNotEmpty
      ? '$cartoPositronUrl?key=$cartoApiKey'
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
