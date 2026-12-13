import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/hazard_info/domain/entities/hazard_entities.dart';
import 'package:find_my_cuak/features/hazard_info/domain/repositories/hazard_repository.dart';
import 'package:find_my_cuak/features/hazard_info/presentation/pages/hazard_feed_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockHazardRepository extends Mock implements HazardRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeConnectivityGateway implements ConnectivityGateway {
  final _ctrl = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;

  @override
  Future<bool> checkOnline() async => true;

  Future<void> dispose() => _ctrl.close();
}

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

  testWidgets(
    'HazardFeedPage renders volcano, earthquake, and ground movement cards at 320x640 with TextScaler 1.3 in Light & Dark mode without overflow',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final hazardRepo = _MockHazardRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      const group = FamilyGroup(
        id: 'g1',
        name: 'Keluarga',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      );
      const member = FamilyMember(
        userId: 'u-budi',
        displayName: 'Budi Santoso',
        role: 'coordinator',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'fresh',
        lat: -7.7829,
        lng: 110.3670,
      );

      final snapshot = HazardSnapshot(
        volcanoes: const [
          VolcanoInfo(
            code: 'MER',
            name: 'Gunung Merapi',
            province: 'DI Yogyakarta',
            kabupaten: 'Sleman',
            lat: -7.5407,
            lng: 110.4457,
            elevationM: 2968,
            statusLevel: 3,
            varSummary: 'Aktivitas vulkanik berada pada Level III (Siaga).',
            recommendation: 'Jauhi radius bahaya 7 km sektor selatan.',
            updatedAtLabel: 'Hari ini 10:00 WIB',
            vonaColorCode: 'ORANGE',
          ),
        ],
        earthquakes: const [
          EarthquakeInfo(
            id: 'eq1',
            title: 'Gempa M 5,2 Bantul',
            magnitude: 5.2,
            depthKm: 12,
            lat: -7.95,
            lng: 110.35,
            location: 'Bantul, DIY',
            intensityMmi: 'III-IV MMI',
            tsunamiPotential: false,
            recommendation: 'Tetap tenang dan waspadai gempa susulan.',
            datetimeWib: '12 Des 2026 09:30 WIB',
          ),
        ],
        groundMovements: const [
          GroundMovementInfo(
            id: 'gm1',
            title: 'Gerakan Tanah Imogiri',
            province: 'DI Yogyakarta',
            city: 'Bantul',
            district: 'Imogiri',
            lat: -7.92,
            lng: 110.39,
            vulnerability: 'Tinggi',
            description: 'Lereng curam berpotensi longsor saat hujan deras.',
            recommendation: 'Pantau retakan tanah di sekitar lereng.',
            datetimeLabel: '12 Des 2026',
          ),
        ],
        fetchedAt: DateTime.now(),
        sourceMode: HazardSourceMode.localReference,
      );

      when(() => familyRepo.loadCachedGroups()).thenReturn([group]);
      when(() => familyRepo.loadCachedMembers()).thenReturn([member]);
      when(() => familyRepo.loadTimeline()).thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
      when(() => hazardRepo.fetchHazards(useLiveBackend: false))
          .thenAnswer((_) async => snapshot);

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
              hazardRepositoryProvider.overrideWithValue(hazardRepo),
              authRepositoryProvider.overrideWithValue(authRepo),
              connectivityGatewayProvider.overrideWithValue(connectivity),
            ],
            child: MaterialApp(
              key: UniqueKey(),
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: child!,
              ),
              home: HazardFeedPage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gunung Merapi'), findsOneWidget);
        expect(
          find.text('Aktivitas vulkanik berada pada Level III (Siaga).'),
          findsNothing,
        );

        await tester.tap(find.text('Gunung Merapi'));
        await tester.pumpAndSettle();
        expect(find.text('Detail Kejadian'), findsOneWidget);
        expect(
          find.text('Aktivitas vulkanik berada pada Level III (Siaga).'),
          findsOneWidget,
        );
        expect(find.text('Rekomendasi Resmi PVMBG:'), findsOneWidget);
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();
        expect(find.text('Detail Kejadian'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Gempa M 5,2 Bantul'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Gempa M 5,2 Bantul'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Gerakan Tanah Imogiri'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Gerakan Tanah Imogiri'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Semua Nasional'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Semua Nasional'));
        await tester.pumpAndSettle();
        expect(find.text('Gunung Merapi'), findsOneWidget);
      }
    },
  );

  testWidgets(
    'HazardFeedPage paginates 10 cards per page without overflow at 320x640 with TextScaler 1.3',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final hazardRepo = _MockHazardRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      final volcanoes = List.generate(
        12,
        (i) => VolcanoInfo(
          code: 'V$i',
          name: 'Gunung Uji ${i + 1}',
          province: 'Jawa Tengah',
          kabupaten: 'Sleman',
          lat: -7.54,
          lng: 110.44,
          elevationM: 2500,
          statusLevel: 2,
          varSummary: 'Ringkasan aktivitas gunung ${i + 1}.',
          recommendation: 'Waspada radius 3 km.',
          updatedAtLabel: 'Hari ini 10:00 WIB',
        ),
      );
      final snapshot = HazardSnapshot(
        volcanoes: volcanoes,
        earthquakes: const [],
        groundMovements: const [],
        fetchedAt: DateTime.now(),
        sourceMode: HazardSourceMode.backendLive,
      );

      when(() => familyRepo.loadCachedGroups()).thenReturn([]);
      when(() => familyRepo.loadCachedMembers()).thenReturn([]);
      when(() => familyRepo.loadTimeline()).thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
      when(() => hazardRepo.fetchHazards(useLiveBackend: any(named: 'useLiveBackend')))
          .thenAnswer((_) async => snapshot);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            familyRepositoryProvider.overrideWithValue(familyRepo),
            hazardRepositoryProvider.overrideWithValue(hazardRepo),
            authRepositoryProvider.overrideWithValue(authRepo),
            connectivityGatewayProvider.overrideWithValue(connectivity),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: const HazardFeedPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gunung Uji 1'), findsOneWidget);
      expect(find.text('Gunung Uji 11'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Berikutnya'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Menampilkan 1–10 dari 12 laporan'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);

      await tester.tap(find.text('Berikutnya'));
      await tester.pumpAndSettle();

      expect(find.text('Gunung Uji 11'), findsOneWidget);
      expect(find.text('Gunung Uji 12'), findsOneWidget);
      expect(find.text('Gunung Uji 1'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('2 / 2'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Menampilkan 11–12 dari 12 laporan'), findsOneWidget);
      expect(find.text('2 / 2'), findsOneWidget);
    },
  );
}
