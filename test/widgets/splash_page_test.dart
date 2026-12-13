import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/app/widgets/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'SplashPage animates cleanly at 320x640 with TextScaler 1.3 in Light & Dark mode and invokes onFinished',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        var finished = false;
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
            home: SplashPage(
              key: UniqueKey(),
              displayDuration: const Duration(milliseconds: 3500),
              onFinished: () => finished = true,
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 1500));
        expect(finished, isFalse);
        expect(find.text('Find My '), findsOneWidget);
        expect(find.text('CUAK'), findsOneWidget);
        expect(find.text('— Cek · Update · Amankan Keluarga —'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 2100));
        expect(finished, isTrue);
      }
    },
  );
}
