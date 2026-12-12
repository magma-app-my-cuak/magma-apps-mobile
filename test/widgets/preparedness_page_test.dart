import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/location/location_gateway.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/preparedness/domain/entities/important_place.dart';
import 'package:find_my_cuak/features/preparedness/domain/repositories/places_repository.dart';
import 'package:find_my_cuak/features/preparedness/presentation/pages/preparedness_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockPlacesRepository extends Mock implements PlacesRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockLocationGateway extends Mock implements LocationGateway {}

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
    'PreparednessPage and _AddPlaceDialog render cleanly at 320x640 with TextScaler 1.3 in Light & Dark mode without overflow',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final placesRepo = _MockPlacesRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      const group = FamilyGroup(
        id: 'g1',
        name: 'Keluarga Santoso',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      );
      const place = ImportantPlace(
        id: 'p1',
        category: PlaceCategory.assemblyPoint,
        label: 'Lapangan Denggung, Sleman',
        address: 'Tridadi, Sleman',
        lat: -7.7198,
        lng: 110.3554,
        isAssemblyPoint: true,
        validationStatus: PlaceValidationStatus.verifiedSafe,
      );

      when(() => familyRepo.loadCachedGroups()).thenReturn([group]);
      when(() => familyRepo.loadCachedMembers()).thenReturn([]);
      when(() => familyRepo.loadTimeline()).thenReturn([
        TimelineEntry(
          id: 't1',
          type: EmergencyLogType.safeCheckIn,
          title: 'Budi aman',
          description: 'Terkonfirmasi aman.',
          createdAt: DateTime.now(),
        ),
      ]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => placesRepo.loadPlaces()).thenReturn([place]);
      when(() => placesRepo.savePlaces(any())).thenAnswer((_) async {});
      when(() => authRepo.restoreSession()).thenAnswer((_) async => null);
      final locationGateway = _MockLocationGateway();
      when(() => locationGateway.captureCurrentLocation()).thenAnswer(
        (_) async => DeviceLocationSnapshot(
          lat: -7.65432,
          lng: 110.43210,
          accuracyM: 8,
          recordedAt: DateTime.now(),
        ),
      );

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
              placesRepositoryProvider.overrideWithValue(placesRepo),
              authRepositoryProvider.overrideWithValue(authRepo),
              connectivityGatewayProvider.overrideWithValue(connectivity),
              locationGatewayProvider.overrideWithValue(locationGateway),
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
              home: PreparednessPage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Siaga & Kesiapsiagaan'), findsOneWidget);
        expect(find.text('Lapangan Denggung, Sleman'), findsOneWidget);

        // Open _AddPlaceDialog via AppBar add button
        await tester.tap(find.byTooltip('Tambah Lokasi / Titik Kumpul'));
        await tester.pumpAndSettle();
        expect(find.text('Tambah & Validasi Lokasi'), findsOneWidget);

        // Open _MapPinPickerDialog via Pilih di Peta directly (no ensureVisible needed), trigger Lokasi Saya, and apply coordinates
        expect(find.text('Pilih di Peta'), findsOneWidget);
        await tester.tap(find.text('Pilih di Peta'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Pilih Pin Lokasi'), findsOneWidget);
        expect(find.text('Lokasi Saya'), findsOneWidget);
        await tester.tap(find.text('Lokasi Saya'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('-7.65432, 110.43210'), findsOneWidget);

        await tester.tap(find.text('Gunakan Lokasi Ini'));
        await tester.pumpAndSettle();

        expect(find.text('-7.65432'), findsOneWidget);
        expect(find.text('110.43210'), findsOneWidget);

        // Open DropdownButtonFormField<PlaceCategory> to ensure zero overflow
        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<PlaceCategory>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<PlaceCategory>));
        await tester.pumpAndSettle();
        expect(find.text('Rumah Orang Tua').last, findsOneWidget);
        await tester.tap(find.text('Rumah Orang Tua').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();

        // Test clean delete location action with confirmation dialog
        await tester.tap(find.byTooltip('Hapus Lokasi'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus Lokasi?'), findsOneWidget);
        await tester.tap(find.text('Hapus'));
        await tester.pumpAndSettle();
        expect(find.text('Lapangan Denggung, Sleman'), findsNothing);

        // Switch segments: Log Darurat and Offline
        await tester.tap(find.text('Log Darurat'));
        await tester.pumpAndSettle();
        expect(find.text('Budi aman'), findsOneWidget);

        await tester.tap(find.text('Offline'));
        await tester.pumpAndSettle();
        expect(
          find.text('Nomor Darurat Cepat (Panggilan Langsung)'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('Panduan Keselamatan Geologi'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Panduan Keselamatan Geologi'), findsOneWidget);
      }

      verify(() => locationGateway.captureCurrentLocation()).called(2);
      verify(() => placesRepo.savePlaces([])).called(2);
    },
  );

  testWidgets(
    '_AddPlaceDialog validates out-of-range coordinates, avoids keyboard overflow (viewInsets 240), falls back safely in map picker, and shows inline GPS warning when Lokasi Saya returns null in Light & Dark mode',
    (tester) async {
      setNarrowViewport(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);

      final familyRepo = _MockFamilyRepository();
      final placesRepo = _MockPlacesRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      when(() => familyRepo.loadCachedGroups()).thenReturn([]);
      when(() => familyRepo.loadCachedMembers()).thenReturn([]);
      when(() => familyRepo.loadTimeline()).thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => placesRepo.loadPlaces()).thenReturn([]);
      when(() => authRepo.restoreSession()).thenAnswer((_) async => null);

      final locationGateway = _MockLocationGateway();
      when(() => locationGateway.captureCurrentLocation())
          .thenAnswer((_) async => null);

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
              placesRepositoryProvider.overrideWithValue(placesRepo),
              authRepositoryProvider.overrideWithValue(authRepo),
              connectivityGatewayProvider.overrideWithValue(connectivity),
              locationGatewayProvider.overrideWithValue(locationGateway),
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
              home: PreparednessPage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Tambah Lokasi / Titik Kumpul'));
        await tester.pumpAndSettle();
        expect(find.text('Tambah & Validasi Lokasi'), findsOneWidget);

        // Enter out-of-range latitude 999 and longitude 200 and verify inline validation keeps dialog open.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Lokasi'),
          'Posko Aman',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Latitude'),
          '999',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Longitude'),
          '200',
        );
        await tester.tap(find.text('Validasi via MAGMA'));
        await tester.pumpAndSettle();

        expect(find.text('Tambah & Validasi Lokasi'), findsOneWidget);
        expect(find.text('Lat -90..90'), findsOneWidget);
        expect(find.text('Lng -180..180'), findsOneWidget);
        expect(find.text('Posko Aman'), findsOneWidget);

        // Tapping Pilih di Peta with invalid coordinates must safely fall back to defaultCenterLat/Lng.
        await tester.ensureVisible(find.text('Pilih di Peta'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pilih di Peta'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Pilih Pin Lokasi'), findsOneWidget);
        expect(find.text('-7.75500, 110.38500'), findsOneWidget);

        // Tapping Lokasi Saya when GPS returns null displays inline warning inside _MapPinPickerDialog.
        await tester.ensureVisible(find.text('Lokasi Saya'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lokasi Saya'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.text(
            'Lokasi GPS belum tersedia. Pastikan izin lokasi & GPS aktif.',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Batal').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Batal').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
      }

      verify(() => locationGateway.captureCurrentLocation()).called(2);
    },
  );
}
