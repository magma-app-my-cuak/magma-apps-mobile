import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/utils/geo_utils.dart';
import 'package:find_my_cuak/features/family_map/presentation/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'MemberStatusBadge menampilkan ikon dan teks label (aksesibilitas Light & Dark)',
      (WidgetTester tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Column(
              children: [
                MemberStatusBadge(status: MemberDisplayStatus.sos),
                MemberStatusBadge(status: MemberDisplayStatus.safe),
                MemberStatusBadge(status: MemberDisplayStatus.attention),
                MemberStatusBadge(status: MemberDisplayStatus.offline),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Butuh Bantuan (SOS)'), findsOneWidget);
      expect(find.text('Aman Terkonfirmasi'), findsOneWidget);
      expect(find.text('Zona Rawan / Belum Konfirmasi'), findsOneWidget);
      expect(find.text('Offline / Lokasi Terakhir'), findsOneWidget);
      expect(find.byIcon(Icons.sos_rounded), findsOneWidget);
      expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);
    }
  });
}
