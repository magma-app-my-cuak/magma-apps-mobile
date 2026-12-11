import 'dart:math' as math;

/// Utilitas geospasial & waktu murni Dart (tanpa dependensi Flutter/Dio).
class GeoUtils {
  const GeoUtils._();

  static const double _earthRadiusKm = 6371.0;

  /// Hitung jarak dua koordinat dalam kilometer menggunakan rumus Haversine (PRD FR-03.4).
  static double haversineKm({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;

  /// Kunci cache koordinat dibulatkan ke 3 desimal (~100 m) sesuai PRD FR-03.3.
  static String coordinateCacheKey(double lat, double lng) {
    return '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}';
  }

  /// Validasi rentang koordinat Indonesia sesuai endpoint MAGMA /my-location.
  static bool isWithinIndonesiaBounds(double lat, double lng) {
    return lat >= -11.5 && lat <= 6.5 && lng >= 94.5 && lng <= 141.5;
  }

  /// Format jarak berbahasa Indonesia (koma sebagai pemisah desimal, PRD Section 12).
  static String formatDistanceKm(double km) {
    if (km < 1.0) {
      return '${(km * 1000).round()} m';
    }
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  /// Format waktu relatif berbahasa Indonesia (PRD FR-02.3).
  static String formatRelativeTime(DateTime? timestamp, {DateTime? now}) {
    if (timestamp == null) return 'Belum pernah';
    final current = now ?? DateTime.now();
    final diff = current.difference(timestamp);
    if (diff.isNegative || diff.inSeconds < 45) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }
}

/// Status visual anggota keluarga (PRD FR-02.1 & FR-02.2).
/// Prioritas: sos (Merah) > attention (Kuning) > safe (Hijau) > offline (Abu-abu).
enum MemberDisplayStatus {
  sos,
  attention,
  safe,
  offline;

  int get priorityRank => switch (this) {
        MemberDisplayStatus.sos => 0,
        MemberDisplayStatus.attention => 1,
        MemberDisplayStatus.safe => 2,
        MemberDisplayStatus.offline => 3,
      };

  String get label => switch (this) {
        MemberDisplayStatus.sos => 'Butuh Bantuan (SOS)',
        MemberDisplayStatus.attention => 'Zona Rawan / Belum Konfirmasi',
        MemberDisplayStatus.safe => 'Aman Terkonfirmasi',
        MemberDisplayStatus.offline => 'Offline / Lokasi Terakhir',
      };

  String get shortLabel => switch (this) {
        MemberDisplayStatus.sos => 'SOS',
        MemberDisplayStatus.attention => 'Waspada',
        MemberDisplayStatus.safe => 'Aman',
        MemberDisplayStatus.offline => 'Offline',
      };
}

/// Aturan prioritas status sesuai PRD FR-02.2:
/// Merah (SOS) > Kuning (Zona Rawan / Belum Merespons) > Hijau (Aman) > Offline.
/// Khusus anggota offline yang sebelumnya SOS, status tetap SOS (Merah).
MemberDisplayStatus resolveMemberDisplayStatus({
  required bool sosActive,
  required String backendSafetyStatus, // safe | sos | unconfirmed
  required String locationFreshness, // fresh | stale | unknown
  required bool isInHazardZone,
  required bool hasUnansweredPing,
}) {
  if (sosActive || backendSafetyStatus == 'sos') {
    return MemberDisplayStatus.sos;
  }
  if (locationFreshness == 'stale' || locationFreshness == 'unknown') {
    return MemberDisplayStatus.offline;
  }
  if (isInHazardZone || hasUnansweredPing || backendSafetyStatus == 'unconfirmed') {
    return MemberDisplayStatus.attention;
  }
  return MemberDisplayStatus.safe;
}
