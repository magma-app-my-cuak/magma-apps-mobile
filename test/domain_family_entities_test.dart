import 'package:find_my_cuak/core/utils/geo_utils.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:find_my_cuak/features/preparedness/domain/entities/important_place.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FamilyGroup & FamilyMember', () {
    test('FamilyGroup.isCoordinator reflects coordinator role', () {
      const coord = FamilyGroup(
        id: 'g1',
        name: 'Keluarga Inti',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      );
      const member = FamilyGroup(
        id: 'g2',
        name: 'Keluarga Besar',
        role: 'member',
        inviteCode: 'CUAK-9315',
      );
      expect(coord.isCoordinator, isTrue);
      expect(member.isCoordinator, isFalse);
    });

    test('FamilyMember.initials handles multi-word, single-word, and empty names', () {
      const twoWords = FamilyMember(
        userId: 'u1',
        displayName: 'Budi Santoso',
        role: 'coordinator',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'fresh',
      );
      const oneWord = FamilyMember(
        userId: 'u2',
        displayName: 'Raka',
        role: 'member',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'fresh',
      );
      const emptyName = FamilyMember(
        userId: 'u3',
        displayName: '   ',
        role: 'member',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'unknown',
      );

      expect(twoWords.initials, 'BS');
      expect(oneWord.initials, 'R');
      expect(emptyName.initials, '?');
    });

    test('FamilyMember.displayStatus prioritizes SOS, then offline, then attention, then safe', () {
      final hazard = GeohazardAssessment(
        lat: -7.59,
        lng: 110.42,
        checkedAt: DateTime(2026, 12, 12),
        volcanoKrbName: 'Gunung Merapi',
        volcanoKrbLevel: 2,
      );
      final inHazard = FamilyMember(
        userId: 'u1',
        displayName: 'Raka',
        role: 'member',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'fresh',
        geohazard: hazard,
      );
      expect(inHazard.displayStatus, MemberDisplayStatus.attention);
      expect(
        inHazard.copyWith(sosActive: true).displayStatus,
        MemberDisplayStatus.sos,
      );
    });
  });

  group('JSON Round-Trips', () {
    test('PendingOfflineMutation JSON round-trip preserves all fields', () {
      final createdAt = DateTime.utc(2026, 12, 12, 5, 30);
      final mutation = PendingOfflineMutation(
        clientEventId: 'evt-1',
        kind: 'checkin',
        familyId: 'fam-1',
        createdAt: createdAt,
        lat: -7.78,
        lng: 110.36,
        message: 'Aman di rumah',
        accuracyM: 12.5,
        batteryPct: 84,
      );

      final decoded = PendingOfflineMutation.fromJson(mutation.toJson());
      expect(decoded.clientEventId, 'evt-1');
      expect(decoded.kind, 'checkin');
      expect(decoded.familyId, 'fam-1');
      expect(decoded.createdAt, createdAt);
      expect(decoded.lat, -7.78);
      expect(decoded.lng, 110.36);
      expect(decoded.message, 'Aman di rumah');
      expect(decoded.accuracyM, 12.5);
      expect(decoded.batteryPct, 84);
    });

    test('TimelineEntry JSON round-trip preserves all fields', () {
      final createdAt = DateTime.utc(2026, 12, 12, 6, 0);
      final entry = TimelineEntry(
        id: 'log-1',
        type: EmergencyLogType.sosTriggered,
        title: 'SOS Aktif',
        description: 'Butuh bantuan',
        createdAt: createdAt,
        actorName: 'Raka',
        isPendingOffline: true,
      );

      final decoded = TimelineEntry.fromJson(entry.toJson());
      expect(decoded.id, 'log-1');
      expect(decoded.type, EmergencyLogType.sosTriggered);
      expect(decoded.title, 'SOS Aktif');
      expect(decoded.description, 'Butuh bantuan');
      expect(decoded.createdAt, createdAt);
      expect(decoded.actorName, 'Raka');
      expect(decoded.isPendingOffline, isTrue);
    });

    test('ImportantPlace JSON round-trip preserves geohazard assessment', () {
      final place = ImportantPlace(
        id: 'p-1',
        category: PlaceCategory.assemblyPoint,
        label: 'Lapangan Denggung',
        address: 'Sleman, DIY',
        lat: -7.7198,
        lng: 110.3554,
        isAssemblyPoint: true,
        validationStatus: PlaceValidationStatus.verifiedSafe,
        geohazard: GeohazardAssessment(
          lat: -7.7198,
          lng: 110.3554,
          checkedAt: DateTime.utc(2026, 12, 12),
          provinsi: 'DI Yogyakarta',
          kabKota: 'Kabupaten Sleman',
          groundMovementLevel: 'Rendah',
        ),
      );

      final decoded = ImportantPlace.fromJson(place.toJson());
      expect(decoded.id, 'p-1');
      expect(decoded.category, PlaceCategory.assemblyPoint);
      expect(decoded.label, 'Lapangan Denggung');
      expect(decoded.isAssemblyPoint, isTrue);
      expect(decoded.validationStatus, PlaceValidationStatus.verifiedSafe);
      expect(decoded.geohazard?.kabKota, 'Kabupaten Sleman');
    });
  });
}
