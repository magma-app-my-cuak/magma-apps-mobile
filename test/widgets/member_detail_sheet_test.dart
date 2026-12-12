import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/member_detail_sheet.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:find_my_cuak/features/hazard_info/domain/entities/hazard_entities.dart';
import 'package:find_my_cuak/features/hazard_info/domain/repositories/hazard_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockHazardRepository extends Mock implements HazardRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  void setNarrowViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('GeohazardZonesGrid renders danger, warn, and safe zones in Light & Dark mode without overflow', (tester) async {
    setNarrowViewport(tester);
    final assessment = GeohazardAssessment(
      lat: -7.5965,
      lng: 110.4272,
      checkedAt: DateTime.now(),
      provinsi: 'DI Yogyakarta',
      kabKota: 'Kabupaten Sleman',
      volcanoKrbName: 'Gunung Merapi',
      volcanoKrbLevel: 2,
      volcanoKrbRemark: 'KRB II awan panas',
      volcanoAdvisoryName: 'Alur Kali Boyong',
      volcanoAdvisoryRemark: 'Prakiraan lahar hujan',
      groundMovementLevel: 'Menengah',
      earthquakeClass: 'Sedang',
    );

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: GeohazardZonesGrid(assessment: assessment),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('1. KRB Gunung Api'), findsOneWidget);
      expect(find.text('2. Advisory Gunung Api (Lahar)'), findsOneWidget);
      expect(find.text('5. KRB Tsunami'), findsOneWidget);
    }
  });

  testWidgets('MemberDetailSheet renders safely even when members list is empty (no StateError)', (tester) async {
    setNarrowViewport(tester);
    final familyRepo = _MockFamilyRepository();
    final hazardRepo = _MockHazardRepository();
    final authRepo = _MockAuthRepository();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga',
      role: 'coordinator',
      inviteCode: 'CUAK-7842',
    );

    when(() => familyRepo.loadCachedGroups()).thenReturn([group]);
    when(() => familyRepo.loadCachedMembers()).thenReturn([]);
    when(() => familyRepo.loadTimeline()).thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
    when(() => hazardRepo.fetchHazards(useLiveBackend: false)).thenAnswer(
      (_) async => HazardSnapshot(
        volcanoes: const [],
        earthquakes: const [],
        groundMovements: const [],
        fetchedAt: DateTime.now(),
        sourceMode: HazardSourceMode.localReference,
      ),
    );

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            familyRepositoryProvider.overrideWithValue(familyRepo),
            hazardRepositoryProvider.overrideWithValue(hazardRepo),
            authRepositoryProvider.overrideWithValue(authRepo),
          ],
          child: MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: MemberDetailSheet(memberId: 'missing-id'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Data anggota belum tersedia.'), findsOneWidget);
    }
  });

  testWidgets('MemberDetailSheet shows missing message instead of another member when memberId is not found in non-empty members', (tester) async {
    setNarrowViewport(tester);
    final familyRepo = _MockFamilyRepository();
    final hazardRepo = _MockHazardRepository();
    final authRepo = _MockAuthRepository();

    const group = FamilyGroup(
      id: 'g1',
      name: 'Keluarga',
      role: 'coordinator',
      inviteCode: 'CUAK-7842',
    );
    const budi = FamilyMember(
      userId: 'u-budi',
      displayName: 'Budi Santoso',
      role: 'coordinator',
      sosActive: false,
      safetyStatus: 'safe',
      locationFreshness: 'fresh',
    );

    when(() => familyRepo.loadCachedGroups()).thenReturn([group]);
    when(() => familyRepo.loadCachedMembers()).thenReturn([budi]);
    when(() => familyRepo.loadTimeline()).thenReturn([]);
    when(() => familyRepo.loadSharingMode()).thenReturn(LocationSharingMode.always);
    when(() => familyRepo.loadPendingQueue()).thenReturn([]);
    when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
    when(() => hazardRepo.fetchHazards(useLiveBackend: false)).thenAnswer(
      (_) async => HazardSnapshot(
        volcanoes: const [],
        earthquakes: const [],
        groundMovements: const [],
        fetchedAt: DateTime.now(),
        sourceMode: HazardSourceMode.localReference,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyRepositoryProvider.overrideWithValue(familyRepo),
          hazardRepositoryProvider.overrideWithValue(hazardRepo),
          authRepositoryProvider.overrideWithValue(authRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: MemberDetailSheet(memberId: 'removed-member-id'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Data anggota belum tersedia.'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsNothing);
  });
}
