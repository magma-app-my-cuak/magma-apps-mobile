import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/app/widgets/liquid_glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const destinations = [
    LiquidGlassNavDestination(
      icon: Icons.map_outlined,
      selectedIcon: Icons.map_rounded,
      label: 'Beranda',
    ),
    LiquidGlassNavDestination(
      icon: Icons.warning_amber_outlined,
      selectedIcon: Icons.warning_amber_rounded,
      label: 'Bencana',
    ),
    LiquidGlassNavDestination(
      icon: Icons.health_and_safety_outlined,
      selectedIcon: Icons.health_and_safety_rounded,
      label: 'Siaga',
    ),
    LiquidGlassNavDestination(
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
      label: 'Keluarga',
    ),
  ];

  testWidgets(
      'LiquidGlassNavBar renders neutral liquid glass with BackdropFilter and handles taps in Light & Dark mode at 320px width',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      var currentIndex = 0;
      final tappedIndices = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                extendBody: true,
                body: const ColoredBox(color: Colors.white),
                bottomNavigationBar: LiquidGlassNavBar(
                  selectedIndex: currentIndex,
                  onDestinationSelected: (idx) {
                    tappedIndices.add(idx);
                    setState(() => currentIndex = idx);
                  },
                  destinations: destinations,
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Bencana'), findsOneWidget);
      expect(find.text('Siaga'), findsOneWidget);
      expect(find.text('Keluarga'), findsOneWidget);

      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bencana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siaga'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluarga'));
      await tester.pumpAndSettle();

      expect(tappedIndices, [0, 1, 2, 3]);
      expect(currentIndex, 3);
      expect(tester.takeException(), isNull);
    }
  });
}
