class ApiEndpoints {
  const ApiEndpoints._();

  // ================= BACKEND FIND MY CUAK (OpenAPI v0.2.0) =================
  static const String health = '/healthz';
  static const String mobileLogin = '/api/v1/auth/login';
  static const String families = '/api/v1/families';
  static String familyMap(String familyId) => '/api/v1/families/$familyId/map';
  static const String locations = '/api/v1/locations';
  static String familyCheckIn(String familyId) =>
      '/api/v1/families/$familyId/checkins';
  static String familySos(String familyId) => '/api/v1/families/$familyId/sos';
  static String resolveSos(String sosId) => '/api/v1/sos/$sosId/resolve';

  // ================= BACKEND HAZARD FEEDS (Sprint 3–4, MobileBearer) =================
  static const String hazardsVolcanoes = '/api/v1/hazards/volcanoes';
  static const String hazardsEarthquakes = '/api/v1/hazards/earthquakes';
  static const String hazardsGroundMovements = '/api/v1/hazards/ground-movements';

  // ================= MAGMA INDONESIA PUBLIK (TANPA TOKEN) =================
  static const String geohazardMyLocation = '/public/geohazard/my-location';

  // ================= MAGMA PROXY / BFF (BER-TOKEN DI SERVER) =================
  static const String proxyVolcanoList = '/volcano/list';
  static const String proxyEarthquakeLatest = '/earthquake-tsunami/latest';
  static const String proxyEarthquakeList = '/earthquake-tsunami';
  static const String proxyDashboardVolcano = '/dashboard/gunung-api';
  static String proxyVolcanoDetail(String code) => '/volcano/detail/$code';
}
