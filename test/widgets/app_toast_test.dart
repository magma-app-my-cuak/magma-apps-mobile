import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/app/widgets/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'showAppToast renders compact white top notification with icon and optional action at 320px width',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      var actionTapped = false;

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
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () {
                    showAppToast(
                      context,
                      message: 'Status SAYA AMAN berhasil dikirim ke grup.',
                      icon: Icons.verified_user_rounded,
                      accentColor: CuakColors.safeInk,
                      actionLabel: 'Tambah Pesan',
                      onAction: () => actionTapped = true,
                    );
                  },
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.text('Status SAYA AMAN berhasil dikirim ke grup.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
      expect(find.text('Tambah Pesan'), findsOneWidget);

      final toastRect = tester.getRect(
        find.text('Status SAYA AMAN berhasil dikirim ke grup.'),
      );
      expect(toastRect.top, lessThan(180));

      await tester.tap(find.text('Tambah Pesan'));
      await tester.pumpAndSettle();

      expect(actionTapped, isTrue);
      expect(
        find.text('Status SAYA AMAN berhasil dikirim ke grup.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
