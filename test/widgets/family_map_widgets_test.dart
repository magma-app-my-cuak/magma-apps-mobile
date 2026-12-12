import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/config/app_config.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/family_action_sheet.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/floating_circle_bar.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/map_layers_sheet.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/quick_checkin_message_sheet.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget wrapNarrow(ThemeData theme, Widget child) {
    return MaterialApp(
      key: UniqueKey(),
      theme: theme,
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(1.3),
        ),
        child: inner!,
      ),
      home: Scaffold(body: child),
    );
  }

  void setNarrowViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('FloatingCircleBar renders without overflow in Light & Dark mode and triggers callbacks', (tester) async {
    setNarrowViewport(tester);
    final groups = [
      const FamilyGroup(
        id: 'g1',
        name: 'Keluarga Santoso Panjang Banget',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      ),
    ];

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      var layersTapped = false;
      var gpsTapped = false;
      await tester.pumpWidget(
        wrapNarrow(
          theme,
          FloatingCircleBar(
            groups: groups,
            activeGroupId: 'g1',
            isOnline: false,
            pendingCount: 2,
            lastUpdatedAt: DateTime.now(),
            onSelectGroup: (_) {},
            onOpenLayers: () => layersTapped = true,
            onUpdateGps: () => gpsTapped = true,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.layers_rounded));
      await tester.tap(find.byIcon(Icons.my_location_rounded));
      expect(layersTapped, isTrue);
      expect(gpsTapped, isTrue);
    }
  });

  testWidgets('FamilyActionSheet renders without overflow in Light & Dark mode at 320px width', (tester) async {
    setNarrowViewport(tester);
    final members = [
      FamilyMember(
        userId: 'u1',
        displayName: 'Raka Pratama Putra',
        role: 'member',
        sosActive: true,
        safetyStatus: 'sos',
        locationFreshness: 'fresh',
        recordedAt: DateTime.now(),
        batteryPct: 18,
        locationLabel: 'Kawasan Kaliurang, Sleman',
        geohazard: GeohazardAssessment(
          lat: -7.59,
          lng: 110.42,
          checkedAt: DateTime.now(),
          volcanoKrbName: 'Gunung Merapi',
          volcanoKrbLevel: 2,
        ),
      ),
    ];

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      var safePressed = false;
      var sosPressed = false;
      var pingPressed = false;
      await tester.pumpWidget(
        wrapNarrow(
          theme,
          Stack(
            children: [
              FamilyActionSheet(
                sortedMembers: members,
                respondedSafeCount: 0,
                isCoordinator: true,
                onSafeCheckIn: () => safePressed = true,
                onTriggerSos: () => sosPressed = true,
                onSendPing: () => pingPressed = true,
                onTapMember: (_) {},
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('SAYA AMAN'));
      expect(safePressed, isTrue);

      await tester.tap(find.text('Ping'));
      expect(pingPressed, isTrue);

      // Accessibility semantics present on hold-to-trigger SOS button.
      expect(find.bySemanticsLabel('Tombol Darurat SOS'), findsOneWidget);

      // Brief tap on SOS must NOT trigger SOS; must show brief-tap hint.
      await tester.tap(find.text('SOS'));
      await tester.pump();
      expect(sosPressed, isFalse);
      expect(
        find.text('Tahan tombol SOS selama 2 detik untuk mengirim darurat.'),
        findsOneWidget,
      );

      // Holding for < 2s does not trigger yet; holding >= 2000ms triggers onTriggerSos.
      final sosGesture = await tester.startGesture(
        tester.getCenter(find.text('SOS')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sosPressed, isFalse);
      await tester.pump(const Duration(milliseconds: 1600));
      await sosGesture.up();
      await tester.pump();
      expect(sosPressed, isTrue);
    }
  });

  testWidgets('MapLayersSheet & QuickCheckinMessageSheet render cleanly in Light & Dark mode', (tester) async {
    setNarrowViewport(tester);
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      var changedCalled = false;
      await tester.pumpWidget(
        wrapNarrow(
          theme,
          MapLayersSheet(
            showVolcanoes: true,
            showEarthquakes: true,
            showAssembly: true,
            enabledWmsIds: {kVsiWmsCatalog.first.id},
            onChanged: ({
              required showVolcanoes,
              required showEarthquakes,
              required showAssembly,
              required enabledWmsIds,
            }) {
              changedCalled = true;
            },
          ),
        ),
      );
      await tester.tap(find.text('Gunung Api Aktif (MAGMA)'));
      await tester.pump();
      expect(changedCalled, isTrue);

      await tester.pumpWidget(
        wrapNarrow(theme, const QuickCheckinMessageSheet()),
      );
      await tester.pump();
      expect(find.text('Saya di rumah'), findsOneWidget);
    }
  });

  testWidgets('FloatingCircleBar renders cleanly when groups list is empty', (tester) async {
    setNarrowViewport(tester);
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        wrapNarrow(
          theme,
          FloatingCircleBar(
            groups: const [],
            activeGroupId: '',
            isOnline: true,
            pendingCount: 0,
            lastUpdatedAt: DateTime.now(),
            onSelectGroup: (_) {},
            onOpenLayers: () {},
            onUpdateGps: () {},
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Belum ada grup keluarga'), findsOneWidget);
    }
  });
}
