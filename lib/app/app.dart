import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/family_circle/presentation/pages/family_circle_page.dart';
import '../features/family_map/presentation/pages/family_map_page.dart';
import '../features/hazard_info/presentation/pages/hazard_feed_page.dart';
import '../features/preparedness/presentation/pages/preparedness_page.dart';
import 'theme/app_theme.dart';
import 'widgets/liquid_glass_nav_bar.dart';

class FindMyCuakApp extends ConsumerWidget {
  const FindMyCuakApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authControllerProvider);

    return MaterialApp(
      title: 'Find My CUAK',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: authAsync.when(
        loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        error: (_, __) => const LoginPage(),
        data: (session) =>
            session == null ? const LoginPage() : const MainShellPage(),
      ),
    );
  }
}

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _tabIndex = 0;

  static const _pages = [
    FamilyMapPage(),
    HazardFeedPage(),
    PreparednessPage(),
    FamilyCirclePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _tabIndex, children: _pages),
      bottomNavigationBar: LiquidGlassNavBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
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
        ],
      ),
    );
  }
}
