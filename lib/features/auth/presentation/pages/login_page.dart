import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/config/app_config.dart';
import '../providers/auth_provider.dart';

enum _BackendAuthMode { firebaseEmail, demoToken }

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _nameCtrl = TextEditingController(text: 'Budi Santoso');
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController(text: AppConfig.demoMobileToken);

  _BackendAuthMode _authMode = _BackendAuthMode.firebaseEmail;
  bool _isRegisterMode = false;
  bool _showBackendForm = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _showPrePermissionThenEnter(Future<void> Function() action) async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.location_on_rounded,
              color: CuakColors.primaryInkFor(ctx),
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Izin Lokasi & Keselamatan')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Find My CUAK memerlukan izin lokasi GPS agar:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              '• Anggota keluarga dapat melihat posisi terakhir Anda saat bencana.',
            ),
            const SizedBox(height: 4),
            const Text(
              '• Sistem dapat mengecek risiko KRB Gunung Api, Gempa, Tsunami & Longsor dari MAGMA Indonesia.',
            ),
            const SizedBox(height: 10),
            Text(
              'Anda tetap bisa memilih mode "Hanya Saat Darurat" atau menjeda berbagi lokasi kapan saja (UU PDP).',
              style: TextStyle(
                fontSize: 12,
                color: CuakColors.mutedFor(ctx),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Nanti Saja'),
          ),
          FilledButton(
            onPressed: () async {
              await ref.read(locationGatewayProvider).requestPermission();
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Izinkan Lokasi'),
          ),
        ],
      ),
    );
    if (proceed == true) {
      await action();
    }
  }

  Future<void> _handleDemoPreview() async {
    await _showPrePermissionThenEnter(() async {
      setState(() {
        _busy = true;
        _error = null;
      });
      await ref.read(authControllerProvider.notifier).loginDemoPreview(
            displayName: _nameCtrl.text.trim().isEmpty
                ? 'Budi Santoso'
                : _nameCtrl.text.trim(),
          );
      if (mounted) setState(() => _busy = false);
    });
  }

  Future<void> _handleFirebaseEmailSubmit() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.length < 6) {
      setState(
        () => _error = 'Masukkan email valid dan sandi minimal 6 karakter.',
      );
      return;
    }
    await _showPrePermissionThenEnter(() async {
      setState(() {
        _busy = true;
        _error = null;
      });
      final notifier = ref.read(authControllerProvider.notifier);
      final name = _nameCtrl.text.trim().isEmpty
          ? email.split('@').first
          : _nameCtrl.text.trim();

      final err = _isRegisterMode
          ? await notifier.registerWithFirebaseEmail(
              email: email,
              password: password,
              displayName: name,
            )
          : await notifier.loginWithFirebaseEmail(
              email: email,
              password: password,
              displayName: name,
            );
      if (mounted) {
        setState(() {
          _busy = false;
          _error = err;
        });
      }
    });
  }

  Future<void> _handleGoogleSignIn() async {
    await _showPrePermissionThenEnter(() async {
      setState(() {
        _busy = true;
        _error = null;
      });
      final err =
          await ref.read(authControllerProvider.notifier).loginWithGoogle();
      if (mounted) {
        setState(() {
          _busy = false;
          _error = err;
        });
      }
    });
  }

  Future<void> _handleDemoTokenSubmit() async {
    final token = _tokenCtrl.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'DEMO_MOBILE_TOKEN tidak boleh kosong.');
      return;
    }
    await _showPrePermissionThenEnter(() async {
      setState(() {
        _busy = true;
        _error = null;
      });
      final err =
          await ref.read(authControllerProvider.notifier).loginWithBackend(
                demoToken: token,
                displayName: _nameCtrl.text.trim().isEmpty
                    ? 'Budi Santoso'
                    : _nameCtrl.text.trim(),
              );
      if (mounted) {
        setState(() {
          _busy = false;
          _error = err;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final muted = CuakColors.mutedFor(context);
    final primaryInk = CuakColors.primaryInkFor(context);

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [CuakColors.primary, CuakColors.primaryStrong],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: CuakColors.primary.withValues(alpha: 0.36),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.shield_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Find My CUAK',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: CuakColors.navyInkFor(context),
                          ),
                        ),
                        Text(
                          'Cek · Update · Amankan Keluarga',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Pantau keselamatan keluarga & kawasan bahaya geologi secara langsung.',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              LiquidGlassCard(
                borderRadius: BorderRadius.circular(24),
                blurSigma: 20,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      InkWell(
                        onTap: () => setState(
                          () => _showBackendForm = !_showBackendForm,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Masuk Akun Keluarga',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      'Firebase: ${AppConfig.firebaseProjectId} · ${firebaseReady ? "Siap" : "Menunggu google-services.json"}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: firebaseReady
                                            ? CuakColors.safeFor(context)
                                            : muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                _showBackendForm
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showBackendForm) ...[
                        const SizedBox(height: 12),
                        SegmentedButton<_BackendAuthMode>(
                          segments: const [
                            ButtonSegment(
                              value: _BackendAuthMode.firebaseEmail,
                              label: Text(
                                'Email Firebase',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment(
                              value: _BackendAuthMode.demoToken,
                              label: Text(
                                'Demo Token BE',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          selected: {_authMode},
                          onSelectionChanged: (set) => setState(() {
                            _authMode = set.first;
                            _error = null;
                          }),
                        ),
                        const SizedBox(height: 12),
                        if (_authMode == _BackendAuthMode.firebaseEmail) ...[
                          if (_isRegisterMode) ...[
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nama Lengkap',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _passwordCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Kata Sandi',
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _busy ? null : _handleFirebaseEmailSubmit,
                            icon: _busy
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: theme.colorScheme.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              _isRegisterMode
                                  ? 'Daftar & Masuk (Firebase → BE)'
                                  : 'Masuk (Firebase → BE)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              _isRegisterMode = !_isRegisterMode;
                              _error = null;
                            }),
                            child: Text(
                              _isRegisterMode
                                  ? 'Sudah punya akun? Masuk di sini'
                                  : 'Belum punya akun? Daftar sekarang',
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    'atau',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                ),
                                const Expanded(child: Divider()),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: CuakColors.surfaceFor(context),
                              foregroundColor: theme.colorScheme.onSurface,
                              side: BorderSide(
                                color: CuakColors.borderFor(context),
                              ),
                            ),
                            onPressed: _busy ? null : _handleGoogleSignIn,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _GoogleLogoMark(size: 20),
                                SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    'Masuk dengan Google',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama Tampilan',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _tokenCtrl,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'DEMO_MOBILE_TOKEN (min. 32 karakter)',
                              prefixIcon: const Icon(Icons.key_rounded),
                              helperText: 'Server: ${AppConfig.backendApiUrl}',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _busy ? null : _handleDemoTokenSubmit,
                            icon: const Icon(Icons.vpn_key_rounded),
                            label: const Text(
                              'Login via POST /api/v1/auth/login',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: CuakColors.sosSoftFor(context),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: CuakColors.sosFor(context)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: CuakColors.sosFor(context),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                      const Divider(height: 28),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _handleDemoPreview,
                        icon: const Icon(Icons.map_rounded),
                        label: const Text('Masuk Mode Preview'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mode preview langsung membuka peta CARTO, WMS PVMBG, dan cek live /public/geohazard/my-location.',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// Logo resmi huruf "G" Google 4 warna (vektor CustomPainter, tajam di semua DPI).
class _GoogleLogoMark extends StatelessWidget {
  const _GoogleLogoMark({this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      rect,
      -135 * math.pi / 180,
      92 * math.pi / 180,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      135 * math.pi / 180,
      92 * math.pi / 180,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      45 * math.pi / 180,
      92 * math.pi / 180,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      -8 * math.pi / 180,
      56 * math.pi / 180,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barHeight = stroke * 0.96;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.5,
        (size.height - barHeight) / 2,
        size.width * 0.48,
        barHeight,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
