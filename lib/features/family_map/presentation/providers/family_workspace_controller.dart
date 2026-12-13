import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';
import '../../domain/entities/family_entities.dart';
import 'offline_sync_controller.dart';

final sosGpsIntervalProvider = Provider<Duration>(
  (ref) => const Duration(minutes: 1),
);

class FamilyWorkspaceState {
  const FamilyWorkspaceState({
    required this.groups,
    required this.activeGroupId,
    required this.members,
    required this.timeline,
    required this.sharingMode,
    required this.lastUpdatedAt,
    this.currentUserId = '',
    this.selectedMemberId,
    this.isLoading = false,
    this.isSyncing = false,
    this.hasSyncedBackend = false,
    this.error,
    this.errorFailure,
    this.statusBannerMessage,
    this.lowSignalMode = false,
  });

  final List<FamilyGroup> groups;
  final String activeGroupId;
  final List<FamilyMember> members;
  final List<TimelineEntry> timeline;
  final LocationSharingMode sharingMode;
  final DateTime lastUpdatedAt;
  final String currentUserId;
  final String? selectedMemberId;
  final bool isLoading;
  final bool isSyncing;
  final bool hasSyncedBackend;
  final String? error;
  final Failure? errorFailure;
  final String? statusBannerMessage;
  final bool lowSignalMode;

  bool get isStale =>
      DateTime.now().difference(lastUpdatedAt) > const Duration(minutes: 30);

  bool get isEmpty => !isLoading && groups.isEmpty;

  FamilyGroup? get activeGroup {
    if (groups.isEmpty) return null;
    for (final g in groups) {
      if (g.id == activeGroupId) return g;
    }
    return groups.first;
  }

  /// Urutkan anggota berdasarkan prioritas status: SOS (Merah) > Waspada (Kuning) > Aman (Hijau) > Offline (PRD FR-02.6).
  List<FamilyMember> get sortedMembers {
    final copy = List<FamilyMember>.from(members);
    copy.sort(
      (a, b) =>
          a.displayStatus.priorityRank.compareTo(b.displayStatus.priorityRank),
    );
    return copy;
  }

  FamilyMember? get currentUser {
    if (members.isEmpty) return null;
    if (currentUserId.isNotEmpty) {
      for (final m in members) {
        if (m.userId == currentUserId) return m;
      }
      return null;
    }
    for (final m in members) {
      if (m.userId == 'u-budi') return m;
    }
    return null;
  }

  int get respondedSafeCount =>
      members.where((m) => m.safetyStatus == 'safe' && !m.sosActive).length;

  FamilyWorkspaceState copyWith({
    List<FamilyGroup>? groups,
    String? activeGroupId,
    List<FamilyMember>? members,
    List<TimelineEntry>? timeline,
    LocationSharingMode? sharingMode,
    DateTime? lastUpdatedAt,
    String? currentUserId,
    String? selectedMemberId,
    bool? isLoading,
    bool? isSyncing,
    bool? hasSyncedBackend,
    String? error,
    Failure? errorFailure,
    bool clearError = false,
    String? statusBannerMessage,
    bool clearBanner = false,
    bool? lowSignalMode,
  }) {
    return FamilyWorkspaceState(
      groups: groups ?? this.groups,
      activeGroupId: activeGroupId ?? this.activeGroupId,
      members: members ?? this.members,
      timeline: timeline ?? this.timeline,
      sharingMode: sharingMode ?? this.sharingMode,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      currentUserId: currentUserId ?? this.currentUserId,
      selectedMemberId: selectedMemberId ?? this.selectedMemberId,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      hasSyncedBackend: hasSyncedBackend ?? this.hasSyncedBackend,
      error: clearError ? null : (error ?? this.error),
      errorFailure: clearError ? null : (errorFailure ?? this.errorFailure),
      statusBannerMessage: clearBanner
          ? null
          : (statusBannerMessage ?? this.statusBannerMessage),
      lowSignalMode: lowSignalMode ?? this.lowSignalMode,
    );
  }
}

class FamilyWorkspaceController extends Notifier<FamilyWorkspaceState> {
  int _authEpoch = 0;
  int _refreshEpoch = 0;
  bool _disposed = false;
  bool _sawAuthSession = false;
  bool _loggedOutOnce = false;
  String? _lastAccessToken;
  bool? _lastOfflinePreview;
  Timer? _sosGpsTimer;
  final Set<String> _notifiedEventIds = <String>{};

  FamilyWorkspaceState _loadFreshLocalState({AuthSession? session}) {
    final now = DateTime.now();
    final repo = ref.read(familyRepositoryProvider);
    final isDemo = session?.isOfflinePreview ?? false;
    final groups = repo.loadCachedGroups(isDemoPreview: isDemo);
    final members = repo.loadCachedMembers(isDemoPreview: isDemo);
    final timeline = repo.loadTimeline(isDemoPreview: isDemo);
    final sharingMode = session != null && session.sharingMode.isNotEmpty
        ? LocationSharingMode.fromApi(session.sharingMode)
        : repo.loadSharingMode();
    final isOnline = ref.read(offlineSyncControllerProvider).isOnline;

    return FamilyWorkspaceState(
      groups: groups,
      activeGroupId: groups.isNotEmpty ? groups.first.id : '',
      members: members,
      timeline: timeline,
      sharingMode: sharingMode,
      lastUpdatedAt: now,
      currentUserId: session?.userId ?? '',
      selectedMemberId: members.isNotEmpty ? members.first.userId : null,
      lowSignalMode: !isOnline,
    );
  }

  @override
  FamilyWorkspaceState build() {
    _disposed = false;
    _stopSosGpsLoop();
    final initialAuth = ref.read(authControllerProvider).valueOrNull;
    _sawAuthSession = initialAuth != null;
    _loggedOutOnce = false;
    _lastAccessToken = initialAuth?.accessToken;
    _lastOfflinePreview = initialAuth?.isOfflinePreview;

    // Sinkronkan status lowSignalMode dan timeline ketika konektivitas/antrean offline berubah.
    ref.listen(offlineSyncControllerProvider, (prev, next) {
      if (prev?.isOnline != next.isOnline) {
        state = state.copyWith(lowSignalMode: !next.isOnline);
      }
      if (prev != null && prev.pendingQueue.length > next.pendingQueue.length) {
        final remainingIds =
            next.pendingQueue.map((e) => e.clientEventId).toSet();
        final flushedIds = prev.pendingQueue
            .map((e) => e.clientEventId)
            .where((id) => !remainingIds.contains(id))
            .toSet();
        if (flushedIds.isNotEmpty) {
          unawaited(_markTimelineSynced(flushedIds));
        }
      }
    });

    // Auto-polling adaptif untuk sinkronisasi 2 HP real-time (15 dtk normal, 8 dtk saat SOS).
    Timer? pollingTimer;
    void schedulePoll() {
      pollingTimer?.cancel();
      if (_disposed) return;
      final hasActiveSos = state.members.any((m) => m.sosActive);
      final interval = Duration(seconds: hasActiveSos ? 8 : 15);
      pollingTimer = Timer(interval, () async {
        if (_disposed) return;
        final isOnline = ref.read(offlineSyncControllerProvider).isOnline;
        if (_isLiveBackend && isOnline && !state.lowSignalMode) {
          await refreshFromBackend(silent: true);
        }
        schedulePoll();
      });
    }

    // Reset state saat logout / ganti akun, dan re-sync saat login live atau Demo Preview.
    ref.listen<AsyncValue<AuthSession?>>(authControllerProvider, (prev, next) {
      if (next is! AsyncData<AuthSession?>) return;
      final nextSession = next.valueOrNull;

      if (nextSession == null) {
        if (_sawAuthSession || prev?.valueOrNull != null) {
          _authEpoch++;
          _refreshEpoch++;
          _stopSosGpsLoop();
          _notifiedEventIds.clear();
          _sawAuthSession = false;
          _loggedOutOnce = true;
          _lastAccessToken = null;
          _lastOfflinePreview = null;
          state = _loadFreshLocalState();
        }
        return;
      }

      final sessionChanged = _loggedOutOnce ||
          !_sawAuthSession ||
          _lastAccessToken != nextSession.accessToken ||
          _lastOfflinePreview != nextSession.isOfflinePreview;

      if (sessionChanged) {
        _authEpoch++;
        _refreshEpoch++;
        _stopSosGpsLoop();
        _notifiedEventIds.clear();
        _loggedOutOnce = false;
        state = _loadFreshLocalState(session: nextSession);
      } else if (nextSession.userId != state.currentUserId ||
          LocationSharingMode.fromApi(nextSession.sharingMode) !=
              state.sharingMode) {
        state = state.copyWith(
          currentUserId: nextSession.userId,
          sharingMode: LocationSharingMode.fromApi(nextSession.sharingMode),
        );
      }

      _sawAuthSession = true;
      _lastAccessToken = nextSession.accessToken;
      _lastOfflinePreview = nextSession.isOfflinePreview;

      if (sessionChanged && !nextSession.isOfflinePreview) {
        refreshFromBackend();
      }
    });

    // Jadwalkan sinkronisasi awal & mulai timer polling.
    Future.microtask(() async {
      if (_disposed) return;
      await refreshFromBackend();
      schedulePoll();
    });
    ref.onDispose(() {
      _disposed = true;
      pollingTimer?.cancel();
      _stopSosGpsLoop();
    });

    return _loadFreshLocalState(session: initialAuth);
  }

  bool get _isLiveBackend {
    final session = ref.read(authControllerProvider).valueOrNull;
    return session != null && !session.isOfflinePreview;
  }

  void _startSosGpsLoop() {
    _stopSosGpsLoop();
    if (_disposed) return;
    final interval = ref.read(sosGpsIntervalProvider);
    final epoch = _authEpoch;
    _sosGpsTimer = Timer.periodic(interval, (_) {
      unawaited(_transmitSosGpsTick(epoch));
    });
  }

  void _stopSosGpsLoop() {
    _sosGpsTimer?.cancel();
    _sosGpsTimer = null;
  }

  Future<void> _transmitSosGpsTick(int epoch) async {
    if (_disposed ||
        epoch != _authEpoch ||
        !(state.currentUser?.sosActive ?? false)) {
      _stopSosGpsLoop();
      return;
    }
    final gps = await ref.read(locationGatewayProvider).captureCurrentLocation();
    if (_disposed ||
        epoch != _authEpoch ||
        !(state.currentUser?.sosActive ?? false)) {
      _stopSosGpsLoop();
      return;
    }
    if (gps == null) return;

    final repo = ref.read(familyRepositoryProvider);
    final eventId = repo.newEventId();
    final isOnline = ref.read(offlineSyncControllerProvider).isOnline;

    if (_isLiveBackend && isOnline) {
      final res = await repo.storeLocation(
        clientEventId: eventId,
        lat: gps.lat,
        lng: gps.lng,
        accuracyM: gps.accuracyM,
        recordedAt: gps.recordedAt,
        batteryPct: gps.batteryPct,
      );
      if (_disposed ||
          epoch != _authEpoch ||
          !(state.currentUser?.sosActive ?? false)) {
        _stopSosGpsLoop();
        return;
      }
      if (res.isLeft()) {
        await ref.read(offlineSyncControllerProvider.notifier).enqueue(
              PendingOfflineMutation(
                clientEventId: eventId,
                kind: 'location',
                familyId: state.activeGroupId,
                createdAt: gps.recordedAt,
                lat: gps.lat,
                lng: gps.lng,
                accuracyM: gps.accuracyM,
                batteryPct: gps.batteryPct,
              ),
            );
      }
    } else if (!isOnline) {
      await ref.read(offlineSyncControllerProvider.notifier).enqueue(
            PendingOfflineMutation(
              clientEventId: eventId,
              kind: 'location',
              familyId: state.activeGroupId,
              createdAt: gps.recordedAt,
              lat: gps.lat,
              lng: gps.lng,
              accuracyM: gps.accuracyM,
              batteryPct: gps.batteryPct,
            ),
          );
    }

    if (_disposed ||
        epoch != _authEpoch ||
        !(state.currentUser?.sosActive ?? false)) {
      return;
    }

    final currentUserId = state.currentUser?.userId;
    if (currentUserId != null) {
      final updatedMembers = state.members.map((m) {
        if (m.userId == currentUserId) {
          return m.copyWith(
            lat: gps.lat,
            lng: gps.lng,
            recordedAt: DateTime.now(),
            locationFreshness: 'fresh',
            batteryPct: gps.batteryPct ?? m.batteryPct,
          );
        }
        return m;
      }).toList();
      state = state.copyWith(
        members: updatedMembers,
        lastUpdatedAt: DateTime.now(),
      );
    }
  }

  void selectGroup(String groupId) {
    if (groupId == state.activeGroupId) return;
    _refreshEpoch++;
    state = state.copyWith(activeGroupId: groupId);
    refreshFromBackend();
  }

  void selectMember(String? memberId) {
    state = state.copyWith(selectedMemberId: memberId);
  }

  Future<String?> setSharingMode(LocationSharingMode mode) async {
    final epoch = _authEpoch;
    final previousMode = state.sharingMode;
    state = state.copyWith(sharingMode: mode, clearError: true);
    await ref.read(familyRepositoryProvider).saveSharingMode(mode);
    final session = ref.read(authControllerProvider).valueOrNull;
    if (session != null && !session.isOfflinePreview) {
      final err = await ref.read(authControllerProvider.notifier).updateProfile(
            displayName: session.displayName,
            emergencyContact: session.emergencyContact,
            sharingMode: mode.apiValue,
          );
      if (_disposed || epoch != _authEpoch) return err;
      if (err != null) {
        state = state.copyWith(sharingMode: previousMode, error: err);
        await ref.read(familyRepositoryProvider).saveSharingMode(previousMode);
        return err;
      }
    }
    return null;
  }

  void toggleLowSignalMode(bool enabled) {
    state = state.copyWith(lowSignalMode: enabled);
  }

  Future<void> refreshFromBackend({bool silent = false}) async {
    final epoch = _authEpoch;
    final refreshEpoch = ++_refreshEpoch;
    final authSession = ref.read(authControllerProvider).valueOrNull;
    if (!_isLiveBackend) {
      state = state.copyWith(
        lastUpdatedAt: DateTime.now(),
        isLoading: false,
        isSyncing: false,
        hasSyncedBackend: true,
        clearError: true,
      );
      return;
    }

    if (!silent) {
      state = state.copyWith(
        isLoading: state.groups.isEmpty,
        isSyncing: true,
        clearBanner: true,
        clearError: true,
      );
    }

    final repo = ref.read(familyRepositoryProvider);
    final groupsRes = await repo.listFamilies();
    if (_disposed || epoch != _authEpoch || refreshEpoch != _refreshEpoch) {
      return;
    }

    await groupsRes.fold(
      (failure) async {
        state = state.copyWith(
          isLoading: false,
          isSyncing: false,
          hasSyncedBackend: true,
          error: failure.message,
          errorFailure: failure,
          statusBannerMessage:
              'Server sedang tidak terjangkau — menampilkan data terakhir dari cache.',
        );
      },
      (groups) async {
        if (groups.isNotEmpty) {
          final activeId = groups.any((g) => g.id == state.activeGroupId)
              ? state.activeGroupId
              : groups.first.id;
          final membersRes = await repo.getFamilyMap(activeId);
          if (_disposed ||
              epoch != _authEpoch ||
              refreshEpoch != _refreshEpoch) {
            return;
          }

          // Fetch detail (for sharing_mode & invite metadata) and timeline (for activeSosId + log) best-effort.
          FamilyDetail? detail;
          List<TimelineEntry>? remoteTimeline;
          try {
            final detailRes = await repo.getFamilyDetail(activeId);
            if (_disposed ||
                epoch != _authEpoch ||
                refreshEpoch != _refreshEpoch) {
              return;
            }
            detail = detailRes.fold((_) => null, (d) => d);
          } catch (_) {
            // Optional detail sync best-effort
          }
          try {
            final timelineRes = await repo.getFamilyTimeline(activeId);
            if (_disposed ||
                epoch != _authEpoch ||
                refreshEpoch != _refreshEpoch) {
              return;
            }
            remoteTimeline = timelineRes.fold((_) => null, (t) => t);
          } catch (_) {
            // Optional timeline sync best-effort
          }

          await membersRes.fold(
            (failure) async {
              state = state.copyWith(
                groups: groups,
                activeGroupId: activeId,
                isLoading: false,
                isSyncing: false,
                hasSyncedBackend: true,
                error: failure.message,
                errorFailure: failure,
                statusBannerMessage:
                    'Server sedang tidak terjangkau — menampilkan data terakhir dari cache.',
              );
            },
            (fetchedMembers) async {
              final detailByUserId = {
                for (final m in detail?.members ?? const <FamilyMember>[])
                  m.userId: m,
              };
              final prevById = {for (final m in state.members) m.userId: m};
              final hadPriorSync = state.hasSyncedBackend;
              final prevTimelineIds = state.timeline.map((e) => e.id).toSet();
              final selfUserId = authSession?.userId ?? state.currentUserId;

              final mergedTimeline = _mergeTimeline(
                remoteTimeline: remoteTimeline,
                localTimeline: state.timeline,
              );

              final resolvedSosIds = _extractResolvedSosIds(mergedTimeline);

              final mergedMembers = fetchedMembers.map((m) {
                final prev = prevById[m.userId];
                final detailMember = detailByUserId[m.userId];
                String? resolvedActiveSosId;
                if (m.sosActive) {
                  resolvedActiveSosId = prev?.activeSosId ??
                      _findActiveSosIdForMember(
                        member: m,
                        timeline: mergedTimeline,
                        resolvedSosIds: resolvedSosIds,
                      );
                }
                final keepGeo = prev?.geohazard != null &&
                    prev?.lat == m.lat &&
                    prev?.lng == m.lng;
                return m.copyWith(
                  sharingMode: detailMember?.sharingMode ?? prev?.sharingMode,
                  joinedAt: detailMember?.joinedAt ?? prev?.joinedAt,
                  activeSosId: resolvedActiveSosId,
                  clearActiveSosId: !m.sosActive,
                  geohazard: keepGeo ? prev!.geohazard : null,
                );
              }).toList();

              final updatedGroups = groups.map((g) {
                if (g.id == activeId && detail != null) {
                  return g.copyWith(
                    inviteCode: detail.group.inviteCode.isNotEmpty
                        ? detail.group.inviteCode
                        : g.inviteCode,
                    inviteExpiresAt:
                        detail.group.inviteExpiresAt ?? g.inviteExpiresAt,
                    memberCount: mergedMembers.isNotEmpty
                        ? mergedMembers.length
                        : g.memberCount,
                  );
                }
                return g;
              }).toList();

              state = state.copyWith(
                groups: updatedGroups,
                activeGroupId: activeId,
                currentUserId: authSession?.userId ?? state.currentUserId,
                members: mergedMembers,
                timeline: mergedTimeline,
                lastUpdatedAt: DateTime.now(),
                isLoading: false,
                isSyncing: false,
                hasSyncedBackend: true,
                clearError: true,
                clearBanner: true,
              );

              await repo.saveCachedGroups(updatedGroups);
              if (_disposed ||
                  epoch != _authEpoch ||
                  refreshEpoch != _refreshEpoch) {
                return;
              }
              await repo.saveCachedMembers(mergedMembers);
              if (_disposed ||
                  epoch != _authEpoch ||
                  refreshEpoch != _refreshEpoch) {
                return;
              }
              if (remoteTimeline != null) {
                await repo.saveTimeline(mergedTimeline);
                if (_disposed ||
                    epoch != _authEpoch ||
                    refreshEpoch != _refreshEpoch) {
                  return;
                }
              }

              // Kelola timer 1-menit GPS sesuai status SOS currentUser.
              if (state.currentUser?.sosActive == true) {
                if (_sosGpsTimer == null) {
                  _startSosGpsLoop();
                }
              } else {
                _stopSosGpsLoop();
              }

              // Deteksi SOS baru dari anggota lain di server → bunyikan notifikasi Darurat Keluarga!
              final notif = ref.read(notificationGatewayProvider);
              final notifiedSosUsers = <String>{};
              for (final m in mergedMembers) {
                final wasSos = prevById[m.userId]?.sosActive ?? false;
                final isSelf = selfUserId.isNotEmpty && m.userId == selfUserId;
                if (m.sosActive && !wasSos && !isSelf) {
                  notifiedSosUsers.add(m.userId);
                  unawaited(
                    notif.showSosNotification(
                      title: '🚨 SOS DARURAT: ${m.displayName}',
                      body:
                          '${m.displayName} mengaktifkan SOS di ${m.locationLabel ?? "lokasi terakhir"}. Buka peta segera!',
                    ),
                  );
                }
              }

              // Deteksi event keluarga terbaru (Ping, SAYA AMAN, SOS Selesai) dari anggota lain
              // agar seluruh anggota grup langsung menerima notifikasi meski FCM server belum aktif.
              if (hadPriorSync && remoteTimeline != null) {
                final now = DateTime.now();
                for (final entry in remoteTimeline) {
                  if (prevTimelineIds.contains(entry.id) ||
                      _notifiedEventIds.contains(entry.id)) {
                    continue;
                  }
                  _notifiedEventIds.add(entry.id);
                  final isSelf = selfUserId.isNotEmpty &&
                      entry.actorUserId != null &&
                      entry.actorUserId == selfUserId;
                  if (isSelf) continue;
                  if (now.difference(entry.createdAt).abs() >
                      const Duration(minutes: 15)) {
                    continue;
                  }
                  final actor = (entry.actorName?.trim().isNotEmpty ?? false)
                      ? entry.actorName!.trim()
                      : 'Anggota Keluarga';
                  final desc = entry.description.trim();
                  switch (entry.type) {
                    case EmergencyLogType.sosTriggered:
                      if (entry.actorUserId == null ||
                          !notifiedSosUsers.contains(entry.actorUserId)) {
                        unawaited(
                          notif.showSosNotification(
                            title: '🚨 SOS DARURAT: $actor',
                            body: desc.isNotEmpty ? desc : entry.title,
                          ),
                        );
                      }
                    case EmergencyLogType.familyPing:
                      unawaited(
                        notif.showInfoNotification(
                          title: '🔔 Ping Keluarga: $actor',
                          body: desc.isNotEmpty
                              ? desc
                              : 'Meminta konfirmasi kondisi keselamatan Anda.',
                        ),
                      );
                    case EmergencyLogType.safeCheckIn:
                      unawaited(
                        notif.showInfoNotification(
                          title: '✅ $actor Terkonfirmasi Aman',
                          body: desc.isNotEmpty ? desc : entry.title,
                        ),
                      );
                    case EmergencyLogType.sosResolved:
                      unawaited(
                        notif.showInfoNotification(
                          title: '✅ Status SOS Selesai: $actor',
                          body: desc.isNotEmpty
                              ? desc
                              : 'Kondisi darurat telah ditandai selesai.',
                        ),
                      );
                    case EmergencyLogType.hazardAlert:
                    case EmergencyLogType.placeAdded:
                      break;
                  }
                }
              } else if (remoteTimeline != null) {
                // Catat ID timeline awal agar riwayat lama tidak memicu spam notifikasi.
                for (final entry in remoteTimeline) {
                  _notifiedEventIds.add(entry.id);
                }
              }

              // Otomatis cek /public/geohazard/my-location untuk anggota BE yang belum punya analisis (PRD F-03).
              for (final m in mergedMembers) {
                if (m.hasCoordinates && m.geohazard == null) {
                  unawaited(refreshMemberGeohazard(m.userId));
                }
              }
            },
          );
        } else {
          // Honest empty state on live backend: never fall back to DemoFamilySeed.
          _stopSosGpsLoop();
          state = state.copyWith(
            groups: const [],
            activeGroupId: '',
            currentUserId: authSession?.userId ?? state.currentUserId,
            members: const [],
            timeline: const [],
            lastUpdatedAt: DateTime.now(),
            isLoading: false,
            isSyncing: false,
            hasSyncedBackend: true,
            clearError: true,
            clearBanner: true,
          );
          await repo.saveCachedGroups(const []);
          if (_disposed ||
              epoch != _authEpoch ||
              refreshEpoch != _refreshEpoch) {
            return;
          }
          await repo.saveCachedMembers(const []);
          if (_disposed ||
              epoch != _authEpoch ||
              refreshEpoch != _refreshEpoch) {
            return;
          }
          await repo.saveTimeline(const []);
        }
        if (_disposed || epoch != _authEpoch || refreshEpoch != _refreshEpoch) {
          return;
        }
        await flushOfflineQueue();
      },
    );
  }

  List<TimelineEntry> _mergeTimeline({
    required List<TimelineEntry>? remoteTimeline,
    required List<TimelineEntry> localTimeline,
  }) {
    if (remoteTimeline == null) return localTimeline;
    final pendingLocals =
        localTimeline.where((e) => e.isPendingOffline).toList();
    final remoteIds = remoteTimeline.map((e) => e.id).toSet();
    final combined = [
      ...pendingLocals.where((p) => !remoteIds.contains(p.id)),
      ...remoteTimeline,
    ];
    combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return combined.take(50).toList();
  }

  Set<String> _extractResolvedSosIds(List<TimelineEntry> timeline) {
    final ids = <String>{};
    for (final e in timeline) {
      if (e.type == EmergencyLogType.sosResolved && e.id.isNotEmpty) {
        ids.add(e.id);
      }
    }
    return ids;
  }

  String? _findActiveSosIdForMember({
    required FamilyMember member,
    required List<TimelineEntry> timeline,
    required Set<String> resolvedSosIds,
  }) {
    for (final e in timeline) {
      if (e.type != EmergencyLogType.sosTriggered) continue;
      if (e.id.isEmpty || resolvedSosIds.contains(e.id)) continue;
      final matchesUserId =
          e.actorUserId != null && e.actorUserId == member.userId;
      final matchesName = e.actorUserId == null &&
          e.actorName != null &&
          e.actorName == member.displayName;
      if (matchesUserId || matchesName) {
        return e.id;
      }
    }
    return null;
  }

  /// Tombol SAYA AMAN (PRD F-05.1): optimistic update + Idempotency-Key + antrean offline.
  Future<String> sendSafeCheckIn({String? message}) async {
    final epoch = _authEpoch;
    _stopSosGpsLoop();
    final now = DateTime.now();
    final repo = ref.read(familyRepositoryProvider);
    final eventId = repo.newEventId();
    final currentUser = state.currentUser;
    final gps = await ref.read(locationGatewayProvider).captureCurrentLocation();
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum check-in dikirim.';
    }

    final lat = gps?.lat ?? currentUser?.lat ?? -7.7829;
    final lng = gps?.lng ?? currentUser?.lng ?? 110.3670;
    final note = (message != null && message.trim().isNotEmpty)
        ? message.trim()
        : 'Terkonfirmasi aman melalui tombol SAYA AMAN.';

    // 1. Optimistic update < 1 detik (PRD AC)
    final updatedMembers = state.members.map((m) {
      if (m.userId == currentUser?.userId) {
        return m.copyWith(
          sosActive: false,
          clearActiveSosId: true,
          safetyStatus: 'safe',
          locationFreshness: 'fresh',
          lat: lat,
          lng: lng,
          recordedAt: now,
          checkInAt: now,
          batteryPct: gps?.batteryPct ?? m.batteryPct,
          latestMessage: note,
          hasUnansweredPing: false,
        );
      }
      return m;
    }).toList();

    var queuedOffline = false;
    final isOnline = ref.read(offlineSyncControllerProvider).isOnline;
    if (_isLiveBackend) {
      final res = await repo.sendSafeCheckIn(
        familyId: state.activeGroupId,
        idempotencyKey: eventId,
        lat: lat,
        lng: lng,
        message: note,
      );
      if (_disposed || epoch != _authEpoch) {
        return 'Sesi berubah sebelum check-in dikirim.';
      }
      if (res.isLeft()) {
        queuedOffline = true;
        await ref.read(offlineSyncControllerProvider.notifier).enqueue(
              PendingOfflineMutation(
                clientEventId: eventId,
                kind: 'checkin',
                familyId: state.activeGroupId,
                createdAt: now,
                lat: lat,
                lng: lng,
                message: note,
              ),
            );
      }
    } else if (!isOnline) {
      queuedOffline = true;
      await ref.read(offlineSyncControllerProvider.notifier).enqueue(
            PendingOfflineMutation(
              clientEventId: eventId,
              kind: 'checkin',
              familyId: state.activeGroupId,
              createdAt: now,
              lat: lat,
              lng: lng,
              message: note,
            ),
          );
    }
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum check-in dikirim.';
    }

    final entry = TimelineEntry(
      id: eventId,
      type: EmergencyLogType.safeCheckIn,
      title: '${currentUser?.displayName ?? "Anda"} mengonfirmasi "SAYA AMAN"',
      description: note,
      createdAt: now,
      actorUserId: currentUser?.userId,
      actorName: currentUser?.displayName,
      isPendingOffline: queuedOffline,
    );

    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(
      members: updatedMembers,
      timeline: updatedTimeline,
      lastUpdatedAt: now,
    );
    _stopSosGpsLoop();
    await repo.saveTimeline(updatedTimeline);

    return queuedOffline
        ? 'Menunggu sinyal — status SAYA AMAN disimpan lokal & akan dikirim otomatis.'
        : 'Status SAYA AMAN berhasil dikirim ke ${state.activeGroup?.name ?? "grup keluarga"}.';
  }

  /// Tombol BUTUH BANTUAN / SOS (PRD F-05.2 & F-05.3).
  Future<String> triggerSos({String? customNote}) async {
    final epoch = _authEpoch;
    final now = DateTime.now();
    final repo = ref.read(familyRepositoryProvider);
    final eventId = repo.newEventId();
    final currentUser = state.currentUser;
    final gps = await ref.read(locationGatewayProvider).captureCurrentLocation();
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum SOS dikirim.';
    }

    final lat = gps?.lat ?? currentUser?.lat ?? -7.7829;
    final lng = gps?.lng ?? currentUser?.lng ?? 110.3670;
    final note = customNote ??
        'DARURAT SOS! Membutuhkan bantuan segera di koordinat GPS terakhir.';

    var sosId = eventId;
    var queuedOffline = false;
    final isOnline = ref.read(offlineSyncControllerProvider).isOnline;

    if (_isLiveBackend) {
      final res = await repo.startSos(
        familyId: state.activeGroupId,
        idempotencyKey: eventId,
        lat: lat,
        lng: lng,
      );
      if (_disposed || epoch != _authEpoch) {
        return 'Sesi berubah sebelum SOS dikirim.';
      }
      await res.fold(
        (_) async {
          queuedOffline = true;
          await ref.read(offlineSyncControllerProvider.notifier).enqueue(
                PendingOfflineMutation(
                  clientEventId: eventId,
                  kind: 'sos',
                  familyId: state.activeGroupId,
                  createdAt: now,
                  lat: lat,
                  lng: lng,
                ),
              );
        },
        (id) async {
          sosId = id;
        },
      );
    } else if (!isOnline) {
      queuedOffline = true;
      await ref.read(offlineSyncControllerProvider.notifier).enqueue(
            PendingOfflineMutation(
              clientEventId: eventId,
              kind: 'sos',
              familyId: state.activeGroupId,
              createdAt: now,
              lat: lat,
              lng: lng,
            ),
          );
    }
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum SOS dikirim.';
    }

    final updatedMembers = state.members.map((m) {
      if (m.userId == currentUser?.userId) {
        return m.copyWith(
          sosActive: true,
          safetyStatus: 'sos',
          locationFreshness: 'fresh',
          lat: lat,
          lng: lng,
          recordedAt: now,
          activeSosId: sosId,
          latestMessage: note,
        );
      }
      return m;
    }).toList();

    final entry = TimelineEntry(
      id: sosId,
      type: EmergencyLogType.sosTriggered,
      title: '🚨 SOS AKTIF — ${currentUser?.displayName ?? "Anda"}',
      description:
          '$note (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
      createdAt: now,
      actorUserId: currentUser?.userId,
      actorName: currentUser?.displayName,
      isPendingOffline: queuedOffline,
    );

    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(
      members: updatedMembers,
      timeline: updatedTimeline,
      lastUpdatedAt: now,
      selectedMemberId: currentUser?.userId,
    );
    await repo.saveTimeline(updatedTimeline);
    _startSosGpsLoop();

    unawaited(
      ref.read(notificationGatewayProvider).showSosNotification(
            title: '🚨 SOS Aktif — ${state.activeGroup?.name ?? "Keluarga"}',
            body:
                'Sinyal darurat dan koordinat GPS Anda telah dikirim ke keluarga.',
          ),
    );

    return queuedOffline
        ? 'Sinyal lemah — SOS masuk antrean otomatis. Anda juga bisa kirim Fallback SMS.'
        : 'Sinyal SOS prioritas tinggi telah dikirim ke seluruh anggota grup!';
  }

  /// Koordinator menandai SOS anggota selesai (POST /api/v1/sos/{id}/resolve).
  Future<String> resolveSosForMember(String memberId) async {
    final epoch = _authEpoch;
    final matches = state.members.where((m) => m.userId == memberId);
    if (matches.isEmpty) {
      return 'Anggota tidak ditemukan.';
    }
    final target = matches.first;
    final now = DateTime.now();
    final repo = ref.read(familyRepositoryProvider);
    final eventId = repo.newEventId();

    var resolvedSosId = target.activeSosId ??
        _findActiveSosIdForMember(
          member: target,
          timeline: state.timeline,
          resolvedSosIds: _extractResolvedSosIds(state.timeline),
        );

    if (_isLiveBackend &&
        resolvedSosId == null &&
        state.activeGroupId.isNotEmpty) {
      try {
        final timelineRes = await repo.getFamilyTimeline(state.activeGroupId);
        if (_disposed || epoch != _authEpoch) {
          return 'Sesi berubah sebelum SOS diselesaikan.';
        }
        final freshTimeline = timelineRes.fold((_) => null, (t) => t);
        if (freshTimeline != null) {
          resolvedSosId = _findActiveSosIdForMember(
            member: target,
            timeline: freshTimeline,
            resolvedSosIds: _extractResolvedSosIds(freshTimeline),
          );
        }
      } catch (_) {
        // Best-effort lookup
      }
    }

    if (_isLiveBackend && resolvedSosId != null) {
      final res = await repo.resolveSos(
        sosId: resolvedSosId,
        idempotencyKey: eventId,
      );
      if (_disposed || epoch != _authEpoch) {
        return 'Sesi berubah sebelum SOS diselesaikan.';
      }
      final failureMsg = res.fold((f) => f.message, (_) => null);
      if (failureMsg != null) {
        state = state.copyWith(error: failureMsg);
        return failureMsg;
      }
    }

    final updatedMembers = state.members.map((m) {
      if (m.userId == memberId) {
        return m.copyWith(
          sosActive: false,
          clearActiveSosId: true,
          safetyStatus: 'safe',
          checkInAt: now,
          latestMessage: 'SOS telah ditandai selesai oleh koordinator.',
        );
      }
      return m;
    }).toList();

    final entry = TimelineEntry(
      id: resolvedSosId ?? eventId,
      type: EmergencyLogType.sosResolved,
      title: 'SOS Selesai — ${target.displayName}',
      description: 'Status darurat telah ditutup dan ditandai aman.',
      createdAt: now,
      actorUserId: target.userId,
      actorName: target.displayName,
    );
    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(members: updatedMembers, timeline: updatedTimeline);
    if (state.currentUser?.sosActive != true) {
      _stopSosGpsLoop();
    }
    await repo.saveTimeline(updatedTimeline);
    return 'SOS ${target.displayName} berhasil ditandai selesai.';
  }

  /// Ping Keluarga massal atau ke anggota tertentu (POST /api/v1/families/{id}/pings).
  Future<String?> sendFamilyPing({
    String? targetUserId,
    String? message,
  }) async {
    final epoch = _authEpoch;
    final now = DateTime.now();
    final repo = ref.read(familyRepositoryProvider);
    final currentUser = state.currentUser;

    if (_isLiveBackend && state.activeGroupId.isNotEmpty) {
      final res = await repo.sendFamilyPing(
        familyId: state.activeGroupId,
        targetUserId: targetUserId,
        message: message,
      );
      if (_disposed || epoch != _authEpoch) {
        return 'Sesi berubah sebelum ping dikirim.';
      }
      return res.fold(
        (failure) => failure.message,
        (remoteEntry) async {
          final updatedMembers = state.members.map((m) {
            if (m.userId == currentUser?.userId) return m;
            if (targetUserId != null && m.userId != targetUserId) return m;
            return m.copyWith(hasUnansweredPing: true);
          }).toList();
          final entry = TimelineEntry(
            id: remoteEntry.id,
            type: remoteEntry.type,
            title:
                'Ping Keluarga dikirim ke ${state.activeGroup?.name ?? "Keluarga"}',
            description: remoteEntry.description,
            createdAt: remoteEntry.createdAt,
            actorUserId: remoteEntry.actorUserId ?? currentUser?.userId,
            actorName: currentUser?.displayName,
          );
          final updatedTimeline = [entry, ...state.timeline];
          state = state.copyWith(
            members: updatedMembers,
            timeline: updatedTimeline,
            lastUpdatedAt: now,
          );
          await repo.saveTimeline(updatedTimeline);
          return null;
        },
      );
    }

    final updatedMembers = state.members.map((m) {
      if (m.userId == currentUser?.userId) return m;
      if (targetUserId != null && m.userId != targetUserId) return m;
      return m.copyWith(hasUnansweredPing: true);
    }).toList();

    final entry = TimelineEntry(
      id: repo.newEventId(),
      type: EmergencyLogType.familyPing,
      title: 'Ping Keluarga dikirim ke ${state.activeGroup?.name ?? "Keluarga"}',
      description: (message != null && message.trim().isNotEmpty)
          ? message.trim()
          : 'Permintaan konfirmasi keselamatan massal dikirim ke seluruh anggota.',
      createdAt: now,
      actorUserId: currentUser?.userId,
      actorName: currentUser?.displayName,
    );
    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(
      members: updatedMembers,
      timeline: updatedTimeline,
      lastUpdatedAt: now,
    );
    _stopSosGpsLoop();
    await repo.saveTimeline(updatedTimeline);
    return null;
  }

  /// Ambil lokasi GPS perangkat, kirim ke BE `/api/v1/locations` (atau antrean offline), dan cek MAGMA `/my-location`.
  Future<String> updateMyLocationFromGps() async {
    final epoch = _authEpoch;
    final gps = await ref.read(locationGatewayProvider).captureCurrentLocation();
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum lokasi diperbarui.';
    }
    if (gps == null) {
      return 'Gagal membaca GPS. Pastikan izin lokasi & layanan GPS aktif.';
    }

    final repo = ref.read(familyRepositoryProvider);
    final eventId = repo.newEventId();
    final isOnline = ref.read(offlineSyncControllerProvider).isOnline;
    if (_isLiveBackend) {
      var shouldQueue = !isOnline;
      if (isOnline) {
        final storeRes = await repo.storeLocation(
          clientEventId: eventId,
          lat: gps.lat,
          lng: gps.lng,
          accuracyM: gps.accuracyM,
          recordedAt: gps.recordedAt,
          batteryPct: gps.batteryPct,
        );
        if (_disposed || epoch != _authEpoch) {
          return 'Sesi berubah sebelum lokasi diperbarui.';
        }
        shouldQueue = storeRes.isLeft();
      }
      if (shouldQueue) {
        await ref.read(offlineSyncControllerProvider.notifier).enqueue(
              PendingOfflineMutation(
                clientEventId: eventId,
                kind: 'location',
                familyId: state.activeGroupId,
                createdAt: gps.recordedAt,
                lat: gps.lat,
                lng: gps.lng,
                accuracyM: gps.accuracyM,
                batteryPct: gps.batteryPct,
              ),
            );
      }
    }

    final geoRes = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: gps.lat,
          lng: gps.lng,
        );
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum lokasi diperbarui.';
    }
    final assessment = geoRes.fold((_) => null, (data) => data);
    final currentUser = state.currentUser;

    final updatedMembers = state.members.map((m) {
      if (m.userId == currentUser?.userId) {
        return m.copyWith(
          lat: gps.lat,
          lng: gps.lng,
          recordedAt: DateTime.now(),
          locationFreshness: 'fresh',
          batteryPct: gps.batteryPct ?? m.batteryPct,
          locationLabel: assessment?.areaLabel ?? 'Lokasi GPS Terkini',
          geohazard: assessment ?? m.geohazard,
        );
      }
      return m;
    }).toList();

    state = state.copyWith(
      members: updatedMembers,
      lastUpdatedAt: DateTime.now(),
      selectedMemberId: currentUser?.userId,
    );
    if (assessment != null && assessment.isInHazardZone) {
      unawaited(
        ref.read(notificationGatewayProvider).showHazardAlertNotification(
              title: '⚠️ Anda Berada di Zona Rawan Geologi',
              body: '${assessment.areaLabel}: ${assessment.humanSummary}',
            ),
      );
    }
    return assessment != null
        ? 'GPS diperbarui (${assessment.areaLabel}) · ${assessment.humanSummary}'
        : 'GPS diperbarui (${gps.lat.toStringAsFixed(4)}, ${gps.lng.toStringAsFixed(4)})';
  }

  /// Cek ulang zona bahaya anggota via REAL MAGMA endpoint `GET /public/geohazard/my-location`.
  Future<GeohazardAssessment?> refreshMemberGeohazard(
    String memberId, {
    bool forceRefresh = false,
  }) async {
    final epoch = _authEpoch;
    final matches = state.members.where((m) => m.userId == memberId);
    if (matches.isEmpty) return null;
    final target = matches.first;
    if (!target.hasCoordinates) return null;

    final result = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: target.lat!,
          lng: target.lng!,
          forceRefresh: forceRefresh,
        );
    if (_disposed || epoch != _authEpoch) return null;

    return result.fold((_) => null, (assessment) {
      final updatedMembers = state.members.map((m) {
        if (m.userId == memberId) {
          return m.copyWith(
            geohazard: assessment,
            locationLabel: assessment.areaLabel,
          );
        }
        return m;
      }).toList();
      state = state.copyWith(members: updatedMembers);
      return assessment;
    });
  }

  /// Buat grup keluarga baru (`POST /api/v1/families` saat live, atau lokal saat demo preview).
  Future<String?> createGroup(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return 'Nama grup tidak boleh kosong.';
    }
    final repo = ref.read(familyRepositoryProvider);
    if (!_isLiveBackend) {
      final group = repo.createLocalGroup(trimmed);
      final updated = [...state.groups, group];
      state = state.copyWith(
        groups: updated,
        activeGroupId: group.id,
      );
      await repo.saveCachedGroups(updated);
      return null;
    }

    final epoch = _authEpoch;
    final res = await repo.createFamily(trimmed);
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum grup dibuat.';
    }
    return res.fold(
      (failure) => failure.message,
      (created) async {
        final updated = [...state.groups, created];
        state = state.copyWith(
          groups: updated,
          activeGroupId: created.id,
          clearError: true,
        );
        await repo.saveCachedGroups(updated);
        await refreshFromBackend();
        return null;
      },
    );
  }

  /// Gabung grup via kode atau tautan `https://cuak.app/join/<code>` (`POST /api/v1/families/join` saat live).
  Future<String?> joinGroupByCode(String rawCode) async {
    final repo = ref.read(familyRepositoryProvider);
    if (!_isLiveBackend) {
      final res = repo.joinLocalGroupByCode(rawCode, state.groups);
      if (res.error != null || res.group == null) {
        return res.error;
      }
      final alreadyExists = state.groups.any((g) => g.id == res.group!.id);
      final updated = alreadyExists
          ? state.groups
          : [...state.groups, res.group!];
      state = state.copyWith(
        groups: updated,
        activeGroupId: res.group!.id,
      );
      await repo.saveCachedGroups(updated);
      return null;
    }

    final validated = repo.extractAndValidateInviteCode(rawCode);
    if (validated.error != null || validated.code == null) {
      return validated.error;
    }
    final epoch = _authEpoch;
    final res = await repo.joinFamily(validated.code!);
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum bergabung ke grup.';
    }
    return res.fold(
      (failure) => failure.message,
      (joined) async {
        final exists = state.groups.any((g) => g.id == joined.id);
        final updated = exists ? state.groups : [...state.groups, joined];
        state = state.copyWith(
          groups: updated,
          activeGroupId: joined.id,
          clearError: true,
        );
        await repo.saveCachedGroups(updated);
        await refreshFromBackend();
        return null;
      },
    );
  }

  /// Putar kode undangan grup (`POST /api/v1/families/{id}/invite/rotate` saat live).
  Future<String?> rotateInviteCode() async {
    final repo = ref.read(familyRepositoryProvider);
    if (state.activeGroupId.isEmpty) {
      return 'Belum ada grup keluarga yang aktif.';
    }
    if (!_isLiveBackend) {
      final updated = state.groups.map((g) {
        if (g.id == state.activeGroupId) {
          return repo.rotateLocalInviteCode(g);
        }
        return g;
      }).toList();
      state = state.copyWith(groups: updated);
      await repo.saveCachedGroups(updated);
      return null;
    }

    final epoch = _authEpoch;
    final res = await repo.rotateInviteCode(state.activeGroupId);
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum kode diputar ulang.';
    }
    return res.fold(
      (failure) => failure.message,
      (rotated) async {
        final updated = state.groups.map((g) {
          if (g.id == state.activeGroupId) {
            return g.copyWith(
              inviteCode: rotated.inviteCode,
              inviteExpiresAt: rotated.inviteExpiresAt,
            );
          }
          return g;
        }).toList();
        state = state.copyWith(groups: updated);
        await repo.saveCachedGroups(updated);
        return null;
      },
    );
  }

  /// Ubah peran anggota (`PATCH /api/v1/families/{id}/members/{user_id}` saat live).
  Future<String?> updateMemberRole({
    required String userId,
    required String role,
  }) async {
    if (state.activeGroupId.isEmpty) {
      return 'Belum ada grup keluarga yang aktif.';
    }
    final repo = ref.read(familyRepositoryProvider);
    if (!_isLiveBackend) {
      final updatedMembers = state.members
          .map((m) => m.userId == userId ? m.copyWith(role: role) : m)
          .toList();
      state = state.copyWith(members: updatedMembers);
      await repo.saveCachedMembers(updatedMembers);
      return null;
    }

    final epoch = _authEpoch;
    final res = await repo.updateMemberRole(
      familyId: state.activeGroupId,
      userId: userId,
      role: role,
    );
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum peran diperbarui.';
    }
    return res.fold(
      (failure) => failure.message,
      (updatedRole) async {
        final updatedMembers = state.members
            .map((m) => m.userId == userId ? m.copyWith(role: updatedRole) : m)
            .toList();
        state = state.copyWith(members: updatedMembers);
        await repo.saveCachedMembers(updatedMembers);
        return null;
      },
    );
  }

  /// Keluarkan anggota atau keluar dari grup (`DELETE /api/v1/families/{id}/members/{user_id}`).
  Future<String?> removeOrLeaveMember(String userId) async {
    if (state.activeGroupId.isEmpty) {
      return 'Belum ada grup keluarga yang aktif.';
    }
    final repo = ref.read(familyRepositoryProvider);
    final isSelf = userId == state.currentUser?.userId ||
        (state.currentUserId.isNotEmpty && userId == state.currentUserId);

    if (!_isLiveBackend) {
      if (isSelf) {
        _stopSosGpsLoop();
        final remainingGroups =
            state.groups.where((g) => g.id != state.activeGroupId).toList();
        final updatedMembers = remainingGroups.isNotEmpty
            ? state.members
                .map(
                  (m) => m.userId == userId
                      ? m.copyWith(
                          sosActive: false,
                          clearActiveSosId: true,
                          safetyStatus: m.sosActive ? 'safe' : m.safetyStatus,
                        )
                      : m,
                )
                .toList()
            : const <FamilyMember>[];
        state = state.copyWith(
          groups: remainingGroups,
          activeGroupId:
              remainingGroups.isNotEmpty ? remainingGroups.first.id : '',
          members: updatedMembers,
        );
        await repo.saveCachedGroups(remainingGroups);
        await repo.saveCachedMembers(updatedMembers);
      } else {
        final remainingMembers =
            state.members.where((m) => m.userId != userId).toList();
        state = state.copyWith(members: remainingMembers);
        await repo.saveCachedMembers(remainingMembers);
      }
      return null;
    }

    final epoch = _authEpoch;
    final res = await repo.removeOrLeaveMember(
      familyId: state.activeGroupId,
      userId: userId,
    );
    if (_disposed || epoch != _authEpoch) {
      return 'Sesi berubah sebelum anggota dikeluarkan.';
    }
    return res.fold(
      (failure) => failure.message,
      (_) async {
        if (isSelf) {
          _stopSosGpsLoop();
          final remainingGroups =
              state.groups.where((g) => g.id != state.activeGroupId).toList();
          state = state.copyWith(
            groups: remainingGroups,
            activeGroupId:
                remainingGroups.isNotEmpty ? remainingGroups.first.id : '',
            members: const [],
          );
          await repo.saveCachedGroups(remainingGroups);
        }
        await refreshFromBackend();
        return null;
      },
    );
  }

  Future<int> flushOfflineQueue() async {
    final result =
        await ref.read(offlineSyncControllerProvider.notifier).flushQueue();
    if (result.flushedIds.isNotEmpty) {
      await _markTimelineSynced(result.flushedIds);
    }
    return result.flushedCount;
  }

  Future<void> _markTimelineSynced(Set<String> flushedIds) async {
    final epoch = _authEpoch;
    if (_disposed) return;
    var changed = false;
    final updatedTimeline = state.timeline.map((e) {
      if (e.isPendingOffline && flushedIds.contains(e.id)) {
        changed = true;
        return TimelineEntry(
          id: e.id,
          type: e.type,
          title: e.title,
          description: '${e.description} (Tersinkronisasi)',
          createdAt: e.createdAt,
          actorUserId: e.actorUserId,
          actorName: e.actorName,
          metadata: e.metadata,
          isPendingOffline: false,
        );
      }
      return e;
    }).toList();
    if (changed && !_disposed && epoch == _authEpoch) {
      state = state.copyWith(timeline: updatedTimeline);
      await ref.read(familyRepositoryProvider).saveTimeline(updatedTimeline);
    }
  }
}

final familyWorkspaceControllerProvider =
    NotifierProvider<FamilyWorkspaceController, FamilyWorkspaceState>(
  FamilyWorkspaceController.new,
);
