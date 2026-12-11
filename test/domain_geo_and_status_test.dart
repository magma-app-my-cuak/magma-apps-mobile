import 'package:find_my_cuak/core/utils/geo_utils.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoUtils', () {
    test('menghitung jarak Haversine Merapi ke Kaliurang dengan akurat', () {
      final km = GeoUtils.haversineKm(
        lat1: -7.5407,
        lng1: 110.4457,
        lat2: -7.5965,
        lng2: 110.4272,
      );
      expect(km, greaterThan(5.5));
      expect(km, lessThan(7.5));
    });

    test('memformat jarak dengan koma desimal bahasa Indonesia', () {
      expect(GeoUtils.formatDistanceKm(0.45), '450 m');
      expect(GeoUtils.formatDistanceKm(6.24), '6,2 km');
    });

    test('membulatkan cache key koordinat ke 3 desimal (~100 m)', () {
      expect(GeoUtils.coordinateCacheKey(-7.59654, 110.42721), '-7.597,110.427');
    });

    test('memvalidasi rentang koordinat Indonesia', () {
      expect(GeoUtils.isWithinIndonesiaBounds(-7.54, 110.44), isTrue);
      expect(GeoUtils.isWithinIndonesiaBounds(35.68, 139.76), isFalse);
    });
  });

  group('Aturan prioritas status anggota (PRD FR-02.2)', () {
    test('SOS selalu prioritas tertinggi bahkan ketika lokasi offline/stale', () {
      final status = resolveMemberDisplayStatus(
        sosActive: true,
        backendSafetyStatus: 'sos',
        locationFreshness: 'stale',
        isInHazardZone: false,
        hasUnansweredPing: false,
      );
      expect(status, MemberDisplayStatus.sos);
    });

    test('Anggota aman tapi berada di zona bahaya berstatus attention (kuning)', () {
      final status = resolveMemberDisplayStatus(
        sosActive: false,
        backendSafetyStatus: 'safe',
        locationFreshness: 'fresh',
        isInHazardZone: true,
        hasUnansweredPing: false,
      );
      expect(status, MemberDisplayStatus.attention);
    });

    test('Anggota dengan lokasi fresh, aman, dan di luar zona bahaya berstatus safe', () {
      final status = resolveMemberDisplayStatus(
        sosActive: false,
        backendSafetyStatus: 'safe',
        locationFreshness: 'fresh',
        isInHazardZone: false,
        hasUnansweredPing: false,
      );
      expect(status, MemberDisplayStatus.safe);
    });

    test('Anggota non-SOS dengan lokasi stale berstatus offline', () {
      final status = resolveMemberDisplayStatus(
        sosActive: false,
        backendSafetyStatus: 'safe',
        locationFreshness: 'stale',
        isInHazardZone: false,
        hasUnansweredPing: false,
      );
      expect(status, MemberDisplayStatus.offline);
    });
  });

  group('GeohazardAssessment', () {
    test('lokasi dalam KRB Merapi terdeteksi rawan & tidak layak titik kumpul', () {
      final assessment = GeohazardAssessment(
        lat: -7.5965,
        lng: 110.4272,
        checkedAt: DateTime(2026, 12, 12),
        volcanoKrbName: 'Gunung Merapi',
        volcanoKrbLevel: 2,
      );
      expect(assessment.isInHazardZone, isTrue);
      expect(assessment.isSafeForAssemblyPoint, isFalse);
      expect(assessment.humanSummary, contains('KRB II Gunung Merapi'));
    });

    test('lokasi di luar KRB & gerakan tanah rendah layak sebagai titik kumpul', () {
      final assessment = GeohazardAssessment(
        lat: -7.7198,
        lng: 110.3554,
        checkedAt: DateTime(2026, 12, 12),
        groundMovementLevel: 'Rendah',
        earthquakeClass: 'Sedang',
      );
      expect(assessment.isInHazardZone, isFalse);
      expect(assessment.isSafeForAssemblyPoint, isTrue);
    });
  });
}
