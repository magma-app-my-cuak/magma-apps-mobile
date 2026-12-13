import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:find_my_cuak/core/location/location_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/auth/presentation/pages/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockLocationGateway extends Mock implements LocationGateway {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('LoginPage renders cleanly without RenderFlex overflow at 320x640 with TextScaler 1.3 in Light & Dark mode', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authRepo = _MockAuthRepository();
    final locationGateway = _MockLocationGateway();
    when(() => authRepo.restoreSession()).thenAnswer((_) async => null);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            locationGatewayProvider.overrideWithValue(locationGateway),
            firebaseReadyProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: const LoginPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Find My CUAK'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      expect(find.text('Masuk Mode Preview'), findsNothing);
      expect(find.text('Demo Token BE'), findsNothing);
    }
  });
}
