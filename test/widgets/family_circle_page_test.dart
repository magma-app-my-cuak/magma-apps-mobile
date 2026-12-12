import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/entities/auth_session.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/family_circle/presentation/pages/family_circle_page.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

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
    'FamilyCirclePage renders active group and QR sheet cleanly at 320x640 with TextScaler 1.3 in Light & Dark mode',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      const group = FamilyGroup(
        id: 'g1',
        name: 'Keluarga Inti Yogyakarta',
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
      );

      when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([group]);
      when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([member]);
      when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => authRepo.restoreSession()).thenAnswer(
        (_) async => AuthSession(
          accessToken: 'demo',
          expiresAt: DateTime.now().add(const Duration(days: 1)),
          isOfflinePreview: true,
          displayName: 'Budi Santoso',
          emergencyContact: '+6281227001122',
        ),
      );

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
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
              home: FamilyCirclePage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Keluarga Inti Yogyakarta'), findsOneWidget);
        expect(find.text('Scan QR'), findsOneWidget);
        await tester.tap(find.text('QR & Undang'));
        await tester.pumpAndSettle();

        expect(find.text('CUAK-7842'), findsOneWidget);
        expect(find.text('Salin Kode'), findsOneWidget);
        Navigator.of(tester.element(find.text('CUAK-7842'))).pop();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'FamilyCirclePage allows editing displayName and emergencyContact in Light & Dark mode at 320x640 with TextScaler 1.3',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      when(
        () => familyRepo.loadCachedGroups(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(
        () => familyRepo.loadCachedMembers(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(
        () => familyRepo.loadTimeline(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);

      final initialSession = AuthSession(
        accessToken: 'demo',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        isOfflinePreview: true,
        displayName: 'Budi Santoso',
        emergencyContact: '+6281227001122',
      );
      final updatedSession = initialSession.copyWith(
        displayName: 'Budi Pratama',
        emergencyContact: '+6281199887766',
      );

      when(() => authRepo.restoreSession()).thenAnswer((_) async => initialSession);
      when(
        () => authRepo.updateProfile(
          displayName: 'Budi Pratama',
          emergencyContact: '+6281199887766',
          sharingMode: 'always',
        ),
      ).thenAnswer((_) async => Right(updatedSession));

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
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
              home: FamilyCirclePage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final editFinder = find.byTooltip('Edit Profil & Kontak Darurat');
        await tester.scrollUntilVisible(
          editFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(editFinder);
        await tester.pumpAndSettle();

        expect(find.text('Edit Profil & Kontak Darurat'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Tampilan'),
          'Budi Pratama',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kontak Darurat'),
          '+6281199887766',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.text('Budi Pratama'), findsOneWidget);
        expect(find.textContaining('+6281199887766'), findsOneWidget);
      }

      verify(
        () => authRepo.updateProfile(
          displayName: 'Budi Pratama',
          emergencyContact: '+6281199887766',
          sharingMode: 'always',
        ),
      ).called(2);
    },
  );

  testWidgets(
    '_EditProfileDialog handles soft keyboard viewInsets (bottom: 260) at 320x640 with TextScaler 1.3 without overflow and Simpan stays tappable in Light & Dark mode',
    (tester) async {
      setNarrowViewport(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);

      final familyRepo = _MockFamilyRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      when(
        () => familyRepo.loadCachedGroups(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(
        () => familyRepo.loadCachedMembers(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(
        () => familyRepo.loadTimeline(
          isDemoPreview: any(named: 'isDemoPreview'),
        ),
      ).thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);

      final initialSession = AuthSession(
        accessToken: 'demo',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        isOfflinePreview: true,
        displayName: 'Budi Santoso',
        emergencyContact: '+6281227001122',
      );
      final updatedSession = initialSession.copyWith(
        displayName: 'Budi Pratama',
        emergencyContact: '+6281199887766',
      );

      when(() => authRepo.restoreSession()).thenAnswer((_) async => initialSession);
      when(
        () => authRepo.updateProfile(
          displayName: 'Budi Pratama',
          emergencyContact: '+6281199887766',
          sharingMode: 'always',
        ),
      ).thenAnswer((_) async => Right(updatedSession));

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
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
              home: FamilyCirclePage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final editFinder = find.byTooltip('Edit Profil & Kontak Darurat');
        await tester.scrollUntilVisible(
          editFinder,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(editFinder);
        await tester.pumpAndSettle();

        expect(find.text('Edit Profil & Kontak Darurat'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Tampilan'),
          'Budi Pratama',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kontak Darurat'),
          '+6281199887766',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Profil & Kontak Darurat'), findsNothing);
        expect(find.text('Budi Pratama'), findsOneWidget);
      }

      verify(
        () => authRepo.updateProfile(
          displayName: 'Budi Pratama',
          emergencyContact: '+6281199887766',
          sharingMode: 'always',
        ),
      ).called(2);
    },
  );

  testWidgets(
    'FamilyCirclePage renders empty-group fallback and Scan QR button cleanly in Light & Dark mode',
    (tester) async {
      setNarrowViewport(tester);
      final familyRepo = _MockFamilyRepository();
      final authRepo = _MockAuthRepository();
      final connectivity = _FakeConnectivityGateway();
      addTearDown(connectivity.dispose);

      when(() => familyRepo.loadCachedGroups(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([]);
      when(() => familyRepo.loadCachedMembers(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([]);
      when(() => familyRepo.loadTimeline(isDemoPreview: any(named: 'isDemoPreview')))
          .thenReturn([]);
      when(() => familyRepo.loadSharingMode())
          .thenReturn(LocationSharingMode.always);
      when(() => familyRepo.loadPendingQueue()).thenReturn([]);
      when(() => authRepo.restoreSession()).thenAnswer((_) async => null);

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              familyRepositoryProvider.overrideWithValue(familyRepo),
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
              home: FamilyCirclePage(key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Belum Ada Grup Keluarga'), findsOneWidget);
        expect(find.text('Gabung Kode'), findsOneWidget);
        expect(find.text('Buat Grup'), findsOneWidget);
        expect(find.text('Scan QR'), findsOneWidget);
      }
    },
  );
}
