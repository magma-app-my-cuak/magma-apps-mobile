import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/app_toast.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../family_map/domain/entities/family_entities.dart';
import '../../../family_map/presentation/providers/family_workspace_controller.dart';

/// Tab 4 (Keluarga) — Manajemen Family Circle (F-01), QR/Kode Undangan,
/// Kontrol Privasi Lokasi (UU PDP), Mode Sinyal Lemah, dan Profil.
class FamilyCirclePage extends ConsumerWidget {
  const FamilyCirclePage({super.key});

  Future<void> _showCreateGroupDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _TextInputDialog(
        title: 'Buat Grup Keluarga Baru',
        labelText: 'Nama Grup',
        hintText: 'Contoh: Keluarga Inti Bandung',
        confirmLabel: 'Buat Grup',
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      ref.read(familyWorkspaceControllerProvider.notifier).createGroup(
            name.trim(),
          );
      if (context.mounted) {
        showAppToast(
          context,
          message: 'Grup "${name.trim()}" berhasil dibuat.',
          icon: Icons.group_add_rounded,
          accentColor: CuakColors.safeInk,
        );
      }
    }
  }

  Future<void> _showJoinGroupDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _TextInputDialog(
        title: 'Gabung Grup dengan Kode',
        labelText: 'Kode Undangan',
        hintText: 'Contoh: CUAK-7842',
        confirmLabel: 'Gabung',
        textCapitalization: TextCapitalization.characters,
      ),
    );
    if (code != null) {
      final err = await ref
          .read(familyWorkspaceControllerProvider.notifier)
          .joinGroupByCode(code);
      if (context.mounted) {
        showAppToast(
          context,
          message: err ?? 'Berhasil bergabung ke grup keluarga!',
          icon: err != null ? Icons.error_outline_rounded : Icons.groups_rounded,
          accentColor: err != null ? CuakColors.sos : CuakColors.safeInk,
        );
      }
    }
  }

  Future<void> _openQrScanner(BuildContext context, WidgetRef ref) async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const _QrInviteScannerPage(),
      ),
    );
    if (scanned == null || scanned.trim().isEmpty || !context.mounted) return;
    final err = await ref
        .read(familyWorkspaceControllerProvider.notifier)
        .joinGroupByCode(scanned.trim());
    if (context.mounted) {
      showAppToast(
        context,
        message: err ?? 'Berhasil bergabung ke grup keluarga via QR!',
        icon: err != null
            ? Icons.error_outline_rounded
            : Icons.qr_code_scanner_rounded,
        accentColor: err != null ? CuakColors.sos : CuakColors.safeInk,
      );
    }
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    AuthSession? session,
  ) async {
    if (session == null) {
      showAppToast(
        context,
        message:
            'Sesi login tidak ditemukan. Masuk terlebih dahulu untuk mengubah profil.',
        icon: Icons.lock_outline_rounded,
        accentColor: CuakColors.warn,
      );
      return;
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialDisplayName: session.displayName,
        initialEmergencyContact: session.emergencyContact,
        sharingMode: session.sharingMode,
      ),
    );
    if (saved == true && context.mounted) {
      showAppToast(
        context,
        message: 'Profil & kontak darurat berhasil diperbarui.',
        icon: Icons.person_outline_rounded,
        accentColor: CuakColors.safeInk,
      );
    }
  }

  Future<void> _showInviteQrSheet(
    BuildContext context,
    WidgetRef ref,
    FamilyGroup group,
  ) async {
    final inviteLink = 'https://cuak.app/join/${group.inviteCode}';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => LiquidGlassBox(
        variant: LiquidGlassVariant.panel,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Undang ke ${group.name}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CuakColors.borderFor(ctx)),
                ),
                child: QrImageView(
                  data: inviteLink,
                  size: 170,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                group.inviteCode,
                style: AppTheme.monoStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: CuakColors.navyInkFor(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: group.inviteCode),
                        );
                        showAppToast(
                          context,
                          message: 'Kode ${group.inviteCode} disalin.',
                          icon: Icons.copy_rounded,
                          accentColor: CuakColors.primaryStrong,
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text(
                        'Salin Kode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Share.share(
                          'Gabung grup keluarga "${group.name}" di Find My CUAK dengan kode ${group.inviteCode} atau tautan $inviteLink',
                        );
                      },
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text(
                        'Bagikan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              if (group.isCoordinator) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    ref
                        .read(familyWorkspaceControllerProvider.notifier)
                        .rotateInviteCode();
                    Navigator.pop(ctx);
                    showAppToast(
                      context,
                      message:
                          'Kode undangan lama dicabut & kode baru dibuat.',
                      icon: Icons.refresh_rounded,
                      accentColor: CuakColors.primaryStrong,
                    );
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Buat Ulang / Cabut Kode Lama'),
                ),
              ],
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(familyWorkspaceControllerProvider);
    final session = ref.watch(authControllerProvider).valueOrNull;
    final activeGroup = workspace.activeGroup;
    final primaryInk = CuakColors.primaryInkFor(context);
    final primarySoft = CuakColors.primarySoftFor(context);
    final muted = CuakColors.mutedFor(context);
    final sosColor = CuakColors.sosFor(context);

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: LiquidGlassAppBar(
          title: const Text(
            'Keluarga & Privasi',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + kToolbarHeight + 12,
            16,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // ================= ACTIVE FAMILY CIRCLE =================
            if (activeGroup == null)
              LiquidGlassCard(
                variant: LiquidGlassVariant.embossedCard,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.groups_rounded, color: primaryInk),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Belum Ada Grup Keluarga',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Buat grup keluarga baru atau gabung dengan kode undangan.',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _showJoinGroupDialog(context, ref),
                            icon: const Icon(Icons.group_add_rounded, size: 18),
                            label: const Text(
                              'Gabung Kode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                _showCreateGroupDialog(context, ref),
                            icon: const Icon(
                              Icons.add_circle_outline_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Buat Grup',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openQrScanner(context, ref),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Scan QR',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
            )
          else
            LiquidGlassCard(
              variant: LiquidGlassVariant.embossedCard,
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.groups_rounded, color: primaryInk),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            activeGroup.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            activeGroup.isCoordinator
                                ? 'Koordinator'
                                : 'Anggota',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: primaryInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Kode Undangan: ${activeGroup.inviteCode} · ${workspace.members.length} anggota terdaftar',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                _showInviteQrSheet(context, ref, activeGroup),
                            icon: const Icon(Icons.qr_code_rounded, size: 18),
                            label: const Text(
                              'QR & Undang',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _showJoinGroupDialog(context, ref),
                            icon: const Icon(Icons.group_add_rounded, size: 18),
                            label: const Text(
                              'Gabung Kode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openQrScanner(context, ref),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Scan QR',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: () => _showCreateGroupDialog(context, ref),
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Buat Grup Keluarga Baru'),
                      ),
                    ),
                  ],
                ),
            ),

          const SizedBox(height: 16),
          // ================= KONTROL PRIVASI LOKASI (PRD FR-01.7 & UU PDP) =================
          const Text(
            'Kontrol Privasi Berbagi Lokasi',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            'Hanya anggota di grup yang sama yang dapat melihat lokasi Anda (UU PDP No. 27/2022).',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 8),
          LiquidGlassCard(
            variant: LiquidGlassVariant.embossedCard,
            child: Column(
              children: LocationSharingMode.values.map((mode) {
                return RadioListTile<LocationSharingMode>(
                  value: mode,
                  groupValue: workspace.sharingMode,
                  title: Text(
                    mode.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  subtitle: Text(
                    mode.description,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(familyWorkspaceControllerProvider.notifier)
                          .setSharingMode(v);
                    }
                  },
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 16),
          // ================= NOTIFIKASI & FCM (PRD FR-04.4) =================
          const Text(
            'Notifikasi & Push FCM',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 8),
          LiquidGlassCard(
            variant: LiquidGlassVariant.embossedCard,
            padding: const EdgeInsets.all(14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '3 Channel Aktif: Darurat Keluarga (SOS) · Peringatan Bencana (MAGMA) · Informasi',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(notificationGatewayProvider)
                              .showSosNotification(
                                title: '🚨 Uji Darurat SOS Keluarga',
                                body:
                                    'Raka membutuhkan bantuan di Kaliurang (6,2 km G. Merapi).',
                              );
                        },
                        icon: Icon(
                          Icons.sos_rounded,
                          size: 16,
                          color: sosColor,
                        ),
                        label: const Text('Uji Notif SOS'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(notificationGatewayProvider)
                              .showHazardAlertNotification(
                                title: '⚠️ Peringatan MAGMA: G. Merapi Siaga',
                                body:
                                    'Rekomendasi PVMBG: jauhi radius 7 km sektor selatan–barat daya.',
                              );
                        },
                        icon: Icon(
                          Icons.notifications_active_rounded,
                          size: 16,
                          color: primaryInk,
                        ),
                        label: const Text('Uji Notif Bencana'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final token = await ref
                              .read(notificationGatewayProvider)
                              .refreshFcmToken();
                          if (!context.mounted) return;
                          if (token == null || token.isEmpty) {
                            showAppToast(
                              context,
                              message:
                                  'Token FCM belum tersedia (pastikan google-services.json terpasang & terhubung internet).',
                              icon: Icons.notifications_off_outlined,
                              accentColor: CuakColors.warn,
                            );
                          } else {
                            await Clipboard.setData(ClipboardData(text: token));
                            if (context.mounted) {
                              showAppToast(
                                context,
                                message:
                                    'Token FCM disalin! Bisa dites lewat Firebase Console → Messaging.',
                                icon: Icons.copy_rounded,
                                accentColor: CuakColors.primaryStrong,
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Salin Token FCM'),
                      ),
                    ],
                  ),
                ],
              ),
          ),

          const SizedBox(height: 16),
          // ================= MODE SINYAL LEMAH & PROFIL =================
          LiquidGlassCard(
            variant: LiquidGlassVariant.embossedCard,
            child: Column(
              children: [
                SwitchListTile(
                  value: workspace.lowSignalMode,
                  title: const Text(
                    'Mode Sinyal Lemah / Hemat Data',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'Nonaktifkan overlay WMS & gambar CCTV otomatis, prioritaskan antrean check-in/SOS.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onChanged: (v) => ref
                      .read(familyWorkspaceControllerProvider.notifier)
                      .toggleLowSignalMode(v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(
                    session?.displayName ?? 'Pengguna Find My CUAK',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Kontak Darurat: ${(session == null || session.emergencyContact.trim().isEmpty) ? "-" : session.emergencyContact}\nSesi: ${session?.isOfflinePreview == true ? "Mode Demo Preview" : "Live Backend JWT"}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit Profil & Kontak Darurat',
                    onPressed: () => _showEditProfileDialog(context, session),
                  ),
                  onTap: () => _showEditProfileDialog(context, session),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.logout_rounded, color: sosColor),
                  title: Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: sosColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.labelText,
    required this.hintText,
    required this.confirmLabel,
    this.textCapitalization = TextCapitalization.none,
  });

  final String title;
  final String labelText;
  final String hintText;
  final String confirmLabel;
  final TextCapitalization textCapitalization;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        textCapitalization: widget.textCapitalization,
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends ConsumerStatefulWidget {
  const _EditProfileDialog({
    required this.initialDisplayName,
    required this.initialEmergencyContact,
    required this.sharingMode,
  });

  final String initialDisplayName;
  final String initialEmergencyContact;
  final String sharingMode;

  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emergencyCtrl;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialDisplayName);
    _emergencyCtrl = TextEditingController(
      text: widget.initialEmergencyContact,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emergencyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final err = await ref.read(authControllerProvider.notifier).updateProfile(
          displayName: _nameCtrl.text.trim(),
          emergencyContact: _emergencyCtrl.text.trim(),
          sharingMode: widget.sharingMode,
        );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _errorText = err;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final sosColor = CuakColors.sosFor(context);
    return AlertDialog(
      scrollable: true,
      title: const Text('Edit Profil & Kontak Darurat'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameCtrl,
              enabled: !_saving,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Tampilan',
                hintText: 'Contoh: Budi Santoso',
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Nama tampilan wajib diisi.';
                }
                if (trimmed.length > 100) {
                  return 'Nama tampilan maksimal 100 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emergencyCtrl,
              enabled: !_saving,
              maxLength: 140,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Kontak Darurat',
                hintText: 'Contoh: +6281227001122',
              ),
              validator: (value) {
                if ((value?.trim().length ?? 0) > 140) {
                  return 'Kontak darurat maksimal 140 karakter.';
                }
                return null;
              },
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: sosColor,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

class _QrInviteScannerPage extends StatefulWidget {
  const _QrInviteScannerPage();

  @override
  State<_QrInviteScannerPage> createState() => _QrInviteScannerPageState();
}

class _QrInviteScannerPageState extends State<_QrInviteScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    for (final barcode in capture.barcodes) {
      final raw = (barcode.rawValue ?? barcode.displayValue ?? '').trim();
      if (raw.isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = CuakColors.surfaceFor(context);
    final border = CuakColors.borderFor(context);
    final ink = CuakColors.inkFor(context);
    final muted = CuakColors.mutedFor(context);
    final sosColor = CuakColors.sosFor(context);
    final primaryInk = CuakColors.primaryInkFor(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Scan QR Undangan',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Lampu Kilat',
            onPressed: () async {
              try {
                await _controller.toggleTorch();
              } catch (_) {
                if (!context.mounted) return;
                showAppToast(
                  context,
                  message: 'Lampu kilat tidak tersedia pada perangkat ini.',
                  icon: Icons.flashlight_off_rounded,
                  accentColor: CuakColors.warn,
                );
              }
            },
            icon: const Icon(Icons.flashlight_on_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (ctx, error) => Container(
              color: CuakColors.canvasFor(ctx),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.videocam_off_rounded,
                      size: 44,
                      color: sosColor,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kamera tidak dapat diakses (${error.errorCode.name}).',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Periksa izin kamera atau gunakan tombol Gabung Kode untuk memasukkan kode undangan secara manual.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CuakColors.primary, width: 3),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      color: primaryInk,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Arahkan kamera ke QR undangan Find My CUAK (tautan atau kode).',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
