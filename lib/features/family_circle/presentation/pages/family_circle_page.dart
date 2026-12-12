import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../family_map/domain/entities/family_entities.dart';
import '../../../family_map/presentation/providers/family_controller.dart';

/// Tab 4 (Keluarga) — Manajemen Family Circle (F-01), QR/Kode Undangan,
/// Kontrol Privasi Lokasi (UU PDP), Mode Sinyal Lemah, dan Profil.
class FamilyCirclePage extends ConsumerWidget {
  const FamilyCirclePage({super.key});

  Future<void> _showCreateGroupDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Grup Keluarga Baru'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Nama Grup',
            hintText: 'Contoh: Keluarga Inti Bandung',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buat Grup'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      ref.read(familyControllerProvider.notifier).createGroup(ctrl.text.trim());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Grup "${ctrl.text.trim()}" berhasil dibuat.')),
        );
      }
    }
  }

  Future<void> _showJoinGroupDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gabung Grup dengan Kode'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Kode Undangan',
            hintText: 'Contoh: CUAK-7842',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gabung'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final err = ref
          .read(familyControllerProvider.notifier)
          .joinGroupByCode(ctrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err ?? 'Berhasil bergabung ke grup keluarga!'),
          ),
        );
      }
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
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Undang ke ${group.name}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: CuakColors.border),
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
                  color: CuakColors.navy,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: group.inviteCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Kode ${group.inviteCode} disalin.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('Salin Kode'),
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
                      label: const Text('Bagikan'),
                    ),
                  ),
                ],
              ),
              if (group.isCoordinator) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    ref.read(familyControllerProvider.notifier).rotateInviteCode();
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Kode undangan lama dicabut & kode baru dibuat.'),
                      ),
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
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(familyControllerProvider);
    final session = ref.watch(authControllerProvider).valueOrNull;
    final activeGroup = workspace.activeGroup;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Keluarga & Privasi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // ================= ACTIVE FAMILY CIRCLE =================
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.groups_rounded,
                          color: CuakColors.primaryStrong),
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
                          color: CuakColors.primarySoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          activeGroup.isCoordinator ? 'Koordinator' : 'Anggota',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: CuakColors.primaryStrong,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kode Undangan: ${activeGroup.inviteCode} · ${workspace.members.length} anggota terdaftar',
                    style: const TextStyle(fontSize: 12.5, color: CuakColors.muted),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              _showInviteQrSheet(context, ref, activeGroup),
                          icon: const Icon(Icons.qr_code_rounded, size: 18),
                          label: const Text('QR & Undang'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showJoinGroupDialog(context, ref),
                          icon: const Icon(Icons.group_add_rounded, size: 18),
                          label: const Text('Gabung Kode'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () => _showCreateGroupDialog(context, ref),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text('Buat Grup Keluarga Baru'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          // ================= KONTROL PRIVASI LOKASI (PRD FR-01.7 & UU PDP) =================
          const Text(
            'Kontrol Privasi Berbagi Lokasi',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 4),
          const Text(
            'Hanya anggota di grup yang sama yang dapat melihat lokasi Anda (UU PDP No. 27/2022).',
            style: TextStyle(fontSize: 12, color: CuakColors.muted),
          ),
          const SizedBox(height: 8),
          Card(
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
                          .read(familyControllerProvider.notifier)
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '3 Channel Aktif: Darurat Keluarga (SOS) · Peringatan Bencana (MAGMA) · Informasi',
                    style: TextStyle(fontSize: 12, color: CuakColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(notificationServiceProvider)
                              .showSosNotification(
                                title: '🚨 Uji Darurat SOS Keluarga',
                                body:
                                    'Raka membutuhkan bantuan di Kaliurang (6,2 km G. Merapi).',
                              );
                        },
                        icon: const Icon(Icons.sos_rounded,
                            size: 16, color: CuakColors.sos),
                        label: const Text('Uji Notif SOS'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(notificationServiceProvider)
                              .showHazardAlertNotification(
                                title: '⚠️ Peringatan MAGMA: G. Merapi Siaga',
                                body:
                                    'Rekomendasi PVMBG: jauhi radius 7 km sektor selatan–barat daya.',
                              );
                        },
                        icon: const Icon(Icons.notifications_active_rounded,
                            size: 16, color: CuakColors.primaryStrong),
                        label: const Text('Uji Notif Bencana'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final token = await ref
                              .read(notificationServiceProvider)
                              .refreshFcmToken();
                          if (!context.mounted) return;
                          if (token == null || token.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Token FCM belum tersedia (pastikan google-services.json terpasang & terhubung internet).',
                                ),
                              ),
                            );
                          } else {
                            await Clipboard.setData(ClipboardData(text: token));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Token FCM disalin! Bisa dites lewat Firebase Console → Messaging.',
                                  ),
                                ),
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
          ),

          const SizedBox(height: 16),
          // ================= MODE SINYAL LEMAH & PROFIL =================
          Card(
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
                      .read(familyControllerProvider.notifier)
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
                    'Kontak Darurat: ${session?.emergencyContact ?? "-"}\nSesi: ${session?.isOfflinePreview == true ? "Mode Demo Preview" : "Live Backend JWT"}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: CuakColors.sos),
                  title: const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: CuakColors.sos,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => ref.read(authControllerProvider.notifier).logout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
