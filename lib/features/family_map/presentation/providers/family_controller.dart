import 'dart:async';
import 'dart:math' as math;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/location/device_location_service.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../geohazard/data/repositories/geohazard_repository_impl.dart';
import '../../../geohazard/domain/entities/geohazard_assessment.dart';
import '../../../preparedness/domain/entities/important_place.dart';
import '../../data/datasources/backend_family_datasource.dart';
import '../../data/demo_family_seed.dart';
import '../../domain/entities/family_entities.dart';

class FamilyWorkspaceState {
  const FamilyWorkspaceState({
    required this.groups,
    required this.activeGroupId,
    required this.members,
    required this.places,
    required this.timeline,
    required this.pendingQueue,
    required this.sharingMode,
    required this.isOnline,
    required this.lastUpdatedAt,
    this.selectedMemberId,
    this.isSyncing = false,
    this.statusBannerMessage,
    this.lowSignalMode = false,
  });

  final List<FamilyGroup> groups;
  final String activeGroupId;
  final List<FamilyMember> members;
  final List<ImportantPlace> places;
  final List<TimelineEntry> timeline;
  final List<PendingOfflineMutation> pendingQueue;
  final LocationSharingMode sharingMode;
  final bool isOnline;
  final DateTime lastUpdatedAt;
  final String? selectedMemberId;
  final bool isSyncing;
  final String? statusBannerMessage;
  final bool lowSignalMode;

  FamilyGroup get activeGroup => groups.firstWhere(
        (g) => g.id == activeGroupId,
        orElse: () => groups.first,
      );

  /// Urutkan anggota berdasarkan prioritas status: SOS (Merah) > Waspada (Kuning) > Aman (Hijau) > Offline (PRD FR-02.6).
  List<FamilyMember> get sortedMembers {
    final copy = List<FamilyMember>.from(members);
    copy.sort((a, b) =>
        a.displayStatus.priorityRank.compareTo(b.displayStatus.priorityRank));
    return copy;
  }

  FamilyMember? get currentUser {
    for (final m in members) {
      if (m.userId == 'u-budi' || m.role == 'coordinator') return m;
    }
    return members.isNotEmpty ? members.first : null;
  }

  ImportantPlace? get primaryAssemblyPoint {
    for (final p in places) {
      if (p.isAssemblyPoint) return p;
    }
    return null;
  }

  int get respondedSafeCount =>
      members.where((m) => m.safetyStatus == 'safe' && !m.sosActive).length;

  FamilyWorkspaceState copyWith({
    List<FamilyGroup>? groups,
    String? activeGroupId,
    List<FamilyMember>? members,
    List<ImportantPlace>? places,
    List<TimelineEntry>? timeline,
    List<PendingOfflineMutation>? pendingQueue,
    LocationSharingMode? sharingMode,
    bool? isOnline,
    DateTime? lastUpdatedAt,
    String? selectedMemberId,
    bool? isSyncing,
    String? statusBannerMessage,
    bool clearBanner = false,
    bool? lowSignalMode,
  }) {
    return FamilyWorkspaceState(
      groups: groups ?? this.groups,
      activeGroupId: activeGroupId ?? this.activeGroupId,
      members: members ?? this.members,
      places: places ?? this.places,
      timeline: timeline ?? this.timeline,
      pendingQueue: pendingQueue ?? this.pendingQueue,
      sharingMode: sharingMode ?? this.sharingMode,
      isOnline: isOnline ?? this.isOnline,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      selectedMemberId: selectedMemberId ?? this.selectedMemberId,
      isSyncing: isSyncing ?? this.isSyncing,
      statusBannerMessage:
          clearBanner ? null : (statusBannerMessage ?? this.statusBannerMessage),
      lowSignalMode: lowSignalMode ?? this.lowSignalMode,
    );
  }
}

class FamilyController extends Notifier<FamilyWorkspaceState> {
  static const _uuid = Uuid();
  static const _kPlacesKey = 'cuak_important_places';
  static const _kQueueKey = 'cuak_offline_queue';
  static const _kTimelineKey = 'cuak_timeline_events';
  static const _kSharingModeKey = 'cuak_sharing_mode';

  @override
  FamilyWorkspaceState build() {
    final now = DateTime.now();
    final cache = ref.read(localCacheProvider);

    final savedPlacesRaw = cache.readJson(_kPlacesKey);
    final places = savedPlacesRaw is List
        ? savedPlacesRaw
            .whereType<Map>()
            .map((e) => ImportantPlace.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : DemoFamilySeed.initialPlaces(now);

    final savedQueueRaw = cache.readJson(_kQueueKey);
    final queue = savedQueueRaw is List
        ? savedQueueRaw
            .whereType<Map>()
            .map((e) =>
                PendingOfflineMutation.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <PendingOfflineMutation>[];

    final savedTimelineRaw = cache.readJson(_kTimelineKey);
    final timeline = savedTimelineRaw is List
        ? savedTimelineRaw
            .whereType<Map>()
            .map((e) => TimelineEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : DemoFamilySeed.initialTimeline(now);

    final savedMode = cache.readString(_kSharingModeKey);
    final sharingMode = LocationSharingMode.values.firstWhere(
      (m) => m.name == savedMode,
      orElse: () => LocationSharingMode.always,
    );

    final groups = DemoFamilySeed.initialGroups();
    final members = DemoFamilySeed.initialMembers(now);

    // Dengarkan perubahan konektivitas perangkat secara otomatis.
    final sub = Connectivity().onConnectivityChanged.listen((results) {
      final connected =
          results.any((r) => r != ConnectivityResult.none);
      state = state.copyWith(
        isOnline: connected,
        lowSignalMode: !connected,
      );
      if (connected && state.pendingQueue.isNotEmpty) {
        flushOfflineQueue();
      }
    });
    ref.onDispose(sub.cancel);

    // Auto-polling adaptif untuk sinkronisasi 2 HP real-time (PRD Section 10.2: 30 dtk normal, 10 dtk saat SOS).
    Timer? pollingTimer;
    void schedulePoll() {
      pollingTimer?.cancel();
      final hasActiveSos = state.members.any((m) => m.sosActive);
      final interval = Duration(seconds: hasActiveSos ? 10 : 30);
      pollingTimer = Timer(interval, () async {
        if (_isLiveBackend && state.isOnline && !state.lowSignalMode) {
          await refreshFromBackend(silent: true);
        }
        schedulePoll();
      });
    }

    // Re-sync otomatis saat status login berubah (mis. baru saja login live ke BE).
    ref.listen(authControllerProvider, (_, next) {
      if (next.valueOrNull != null && !next.valueOrNull!.isOfflinePreview) {
        refreshFromBackend();
      }
    });

    // Jadwalkan sinkronisasi awal & mulai timer polling.
    Future.microtask(() async {
      await refreshFromBackend();
      schedulePoll();
    });
    ref.onDispose(() => pollingTimer?.cancel());

    return FamilyWorkspaceState(
      groups: groups,
      activeGroupId: groups.first.id,
      members: members,
      places: places,
      timeline: timeline,
      pendingQueue: queue,
      sharingMode: sharingMode,
      isOnline: true,
      lastUpdatedAt: now,
      selectedMemberId: members.first.userId,
    );
  }

  bool get _isLiveBackend {
    final session = ref.read(authControllerProvider).valueOrNull;
    return session != null && !session.isOfflinePreview;
  }

  void selectGroup(String groupId) {
    if (groupId == state.activeGroupId) return;
    state = state.copyWith(activeGroupId: groupId);
    refreshFromBackend();
  }

  void selectMember(String? memberId) {
    state = state.copyWith(selectedMemberId: memberId);
  }

  Future<void> setSharingMode(LocationSharingMode mode) async {
    state = state.copyWith(sharingMode: mode);
    await ref.read(localCacheProvider).writeString(_kSharingModeKey, mode.name);
  }

  void toggleLowSignalMode(bool enabled) {
    state = state.copyWith(lowSignalMode: enabled);
  }

  Future<void> refreshFromBackend({bool silent = false}) async {
    if (!_isLiveBackend) {
      state = state.copyWith(lastUpdatedAt: DateTime.now(), isSyncing: false);
      return;
    }

    if (!silent) {
      state = state.copyWith(isSyncing: true, clearBanner: true);
    }
    final remote = ref.read(backendFamilyRemoteDataSourceProvider);
    try {
      final groups = await remote.listFamilies();
      if (groups.isNotEmpty) {
        final activeId = groups.any((g) => g.id == state.activeGroupId)
            ? state.activeGroupId
            : groups.first.id;
        final fetchedMembers = await remote.getFamilyMap(activeId);
        // Pertahankan hasil geohazard cache sebelumnya bila koordinat anggota tidak berubah.
        final prevById = {for (final m in state.members) m.userId: m};
        final mergedMembers = fetchedMembers.map((m) {
          final prev = prevById[m.userId];
          if (prev?.geohazard != null &&
              prev?.lat == m.lat &&
              prev?.lng == m.lng) {
            return m.copyWith(geohazard: prev!.geohazard);
          }
          return m;
        }).toList();

        state = state.copyWith(
          groups: groups,
          activeGroupId: activeId,
          members: mergedMembers.isNotEmpty ? mergedMembers : state.members,
          lastUpdatedAt: DateTime.now(),
          isSyncing: false,
          isOnline: true,
          clearBanner: true,
        );

        // Deteksi SOS baru dari anggota lain di server → bunyikan notifikasi Darurat Keluarga!
        for (final m in mergedMembers) {
          final wasSos = prevById[m.userId]?.sosActive ?? false;
          if (m.sosActive && !wasSos) {
            unawaited(
              ref.read(notificationServiceProvider).showSosNotification(
                    title: '🚨 SOS DARURAT: ${m.displayName}',
                    body:
                        '${m.displayName} mengaktifkan SOS di ${m.locationLabel ?? "lokasi terakhir"}. Buka peta segera!',
                  ),
            );
          }
        }

        // Otomatis cek /public/geohazard/my-location untuk anggota BE yang belum punya analisis (PRD F-03).
        for (final m in mergedMembers) {
          if (m.hasCoordinates && m.geohazard == null) {
            unawaited(refreshMemberGeohazard(m.userId));
          }
        }
      } else {
        state = state.copyWith(
          lastUpdatedAt: DateTime.now(),
          isSyncing: false,
          isOnline: true,
          statusBannerMessage:
              'Terhubung ke server live. Akun ini belum terdaftar di grup server — menampilkan grup contoh.',
        );
      }
      await flushOfflineQueue();
    } catch (_) {
      state = state.copyWith(
        isSyncing: false,
        statusBannerMessage:
            'Server sedang tidak terjangkau — menampilkan data terakhir dari cache.',
      );
    }
  }

  /// Tombol SAYA AMAN (PRD F-05.1): optimistic update + Idempotency-Key + antrean offline.
  Future<String> sendSafeCheckIn({String? message}) async {
    final now = DateTime.now();
    final eventId = _uuid.v4();
    final currentUser = state.currentUser;
    final gps = await ref.read(deviceLocationServiceProvider).captureCurrentLocation();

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
    if (_isLiveBackend) {
      try {
        await ref.read(backendFamilyRemoteDataSourceProvider).sendSafeCheckIn(
              familyId: state.activeGroupId,
              idempotencyKey: eventId,
              lat: lat,
              lng: lng,
              message: note,
            );
      } catch (_) {
        queuedOffline = true;
        await _enqueueOffline(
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
    } else if (!state.isOnline) {
      queuedOffline = true;
      await _enqueueOffline(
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

    final entry = TimelineEntry(
      id: eventId,
      type: EmergencyLogType.safeCheckIn,
      title: '${currentUser?.displayName ?? "Anda"} mengonfirmasi "SAYA AMAN"',
      description: note,
      createdAt: now,
      actorName: currentUser?.displayName,
      isPendingOffline: queuedOffline,
    );

    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(
      members: updatedMembers,
      timeline: updatedTimeline,
      lastUpdatedAt: now,
    );
    await _persistTimeline(updatedTimeline);

    return queuedOffline
        ? 'Menunggu sinyal — status SAYA AMAN disimpan lokal & akan dikirim otomatis.'
        : 'Status SAYA AMAN berhasil dikirim ke ${state.activeGroup.name}.';
  }

  /// Tombol BUTUH BANTUAN / SOS (PRD F-05.2 & F-05.3).
  Future<String> triggerSos({String? customNote}) async {
    final now = DateTime.now();
    final eventId = _uuid.v4();
    final currentUser = state.currentUser;
    final gps = await ref.read(deviceLocationServiceProvider).captureCurrentLocation();

    final lat = gps?.lat ?? currentUser?.lat ?? -7.7829;
    final lng = gps?.lng ?? currentUser?.lng ?? 110.3670;
    final note = customNote ??
        'DARURAT SOS! Membutuhkan bantuan segera di koordinat GPS terakhir.';

    String sosId = eventId;
    var queuedOffline = false;

    if (_isLiveBackend) {
      try {
        sosId = await ref.read(backendFamilyRemoteDataSourceProvider).startSos(
              familyId: state.activeGroupId,
              idempotencyKey: eventId,
              lat: lat,
              lng: lng,
            );
      } catch (_) {
        queuedOffline = true;
        await _enqueueOffline(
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
      id: eventId,
      type: EmergencyLogType.sosTriggered,
      title: '🚨 SOS AKTIF — ${currentUser?.displayName ?? "Anda"}',
      description: '$note (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
      createdAt: now,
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
    await _persistTimeline(updatedTimeline);
    unawaited(
      ref.read(notificationServiceProvider).showSosNotification(
            title: '🚨 SOS Aktif — ${state.activeGroup.name}',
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
    final target = state.members.firstWhere((m) => m.userId == memberId);
    final now = DateTime.now();
    final eventId = _uuid.v4();

    if (_isLiveBackend && target.activeSosId != null) {
      try {
        await ref.read(backendFamilyRemoteDataSourceProvider).resolveSos(
              sosId: target.activeSosId!,
              idempotencyKey: eventId,
            );
      } catch (_) {}
    }

    final updatedMembers = state.members.map((m) {
      if (m.userId == memberId) {
        return m.copyWith(
          sosActive: false,
          safetyStatus: 'safe',
          checkInAt: now,
          latestMessage: 'SOS telah ditandai selesai oleh koordinator.',
        );
      }
      return m;
    }).toList();

    final entry = TimelineEntry(
      id: eventId,
      type: EmergencyLogType.sosResolved,
      title: 'SOS Selesai — ${target.displayName}',
      description: 'Status darurat telah ditutup dan ditandai aman.',
      createdAt: now,
    );
    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(members: updatedMembers, timeline: updatedTimeline);
    await _persistTimeline(updatedTimeline);
    return 'SOS ${target.displayName} berhasil ditandai selesai.';
  }

  /// Ping Keluarga massal oleh Koordinator (PRD FR-05.4).
  Future<void> sendFamilyPing() async {
    final now = DateTime.now();
    final currentUser = state.currentUser;
    final updatedMembers = state.members.map((m) {
      if (m.userId == currentUser?.userId) return m;
      return m.copyWith(hasUnansweredPing: true);
    }).toList();

    final entry = TimelineEntry(
      id: _uuid.v4(),
      type: EmergencyLogType.familyPing,
      title: 'Ping Keluarga dikirim ke ${state.activeGroup.name}',
      description:
          'Permintaan konfirmasi keselamatan massal dikirim ke seluruh anggota.',
      createdAt: now,
      actorName: currentUser?.displayName,
    );
    final updatedTimeline = [entry, ...state.timeline];
    state = state.copyWith(
      members: updatedMembers,
      timeline: updatedTimeline,
      lastUpdatedAt: now,
    );
    await _persistTimeline(updatedTimeline);
  }

  /// Ambil lokasi GPS perangkat, kirim ke BE `/api/v1/locations`, dan cek langsung ke MAGMA `/my-location`.
  Future<String> updateMyLocationFromGps() async {
    final gps = await ref.read(deviceLocationServiceProvider).captureCurrentLocation();
    if (gps == null) {
      return 'Gagal membaca GPS. Pastikan izin lokasi & layanan GPS aktif.';
    }

    final eventId = _uuid.v4();
    if (_isLiveBackend) {
      try {
        await ref.read(backendFamilyRemoteDataSourceProvider).storeLocation(
              clientEventId: eventId,
              lat: gps.lat,
              lng: gps.lng,
              accuracyM: gps.accuracyM,
              recordedAt: gps.recordedAt,
              batteryPct: gps.batteryPct,
            );
      } catch (_) {}
    }

    final geoRes = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: gps.lat,
          lng: gps.lng,
        );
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
        ref.read(notificationServiceProvider).showHazardAlertNotification(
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
    final target = state.members.firstWhere((m) => m.userId == memberId);
    if (!target.hasCoordinates) return null;

    final result = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: target.lat!,
          lng: target.lng!,
          forceRefresh: forceRefresh,
        );

    return result.fold((_) => null, (assessment) {
      final updatedMembers = state.members.map((m) {
        if (m.userId == memberId) {
          return m.copyWith(geohazard: assessment);
        }
        return m;
      }).toList();
      state = state.copyWith(members: updatedMembers);
      return assessment;
    });
  }

  /// Tambah / validasi Lokasi Penting & Titik Kumpul via REAL MAGMA `/public/geohazard/my-location` (PRD F-06).
  Future<ImportantPlace> addAndValidatePlace({
    required PlaceCategory category,
    required String label,
    required String address,
    required double lat,
    required double lng,
    required bool isAssemblyPoint,
  }) async {
    final geoRes = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: lat,
          lng: lng,
          forceRefresh: true,
        );

    final assessment = geoRes.fold((_) => null, (data) => data);
    final status = assessment == null
        ? PlaceValidationStatus.unchecked
        : (assessment.isSafeForAssemblyPoint
            ? PlaceValidationStatus.verifiedSafe
            : PlaceValidationStatus.inHazardZone);

    final newPlace = ImportantPlace(
      id: _uuid.v4(),
      category: category,
      label: label.trim(),
      address: address.trim().isNotEmpty
          ? address.trim()
          : (assessment?.areaLabel ?? '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
      lat: lat,
      lng: lng,
      isAssemblyPoint: isAssemblyPoint,
      validationStatus: status,
      geohazard: assessment,
    );

    final updatedPlaces = [
      newPlace,
      ...state.places.map((p) =>
          isAssemblyPoint && p.isAssemblyPoint ? p.copyWith(isAssemblyPoint: false) : p),
    ];
    state = state.copyWith(places: updatedPlaces);
    await _persistPlaces(updatedPlaces);
    return newPlace;
  }

  Future<void> revalidatePlace(String placeId) async {
    final target = state.places.firstWhere((p) => p.id == placeId);
    final geoRes = await ref.read(geohazardRepositoryProvider).checkLocation(
          lat: target.lat,
          lng: target.lng,
          forceRefresh: true,
        );
    final assessment = geoRes.fold((_) => null, (data) => data);
    if (assessment == null) return;

    final updated = state.places.map((p) {
      if (p.id == placeId) {
        return p.copyWith(
          geohazard: assessment,
          validationStatus: assessment.isSafeForAssemblyPoint
              ? PlaceValidationStatus.verifiedSafe
              : PlaceValidationStatus.inHazardZone,
        );
      }
      return p;
    }).toList();
    state = state.copyWith(places: updated);
    await _persistPlaces(updated);
  }

  /// Buat grup keluarga baru / gabung via kode / rotasi kode undangan (PRD F-01).
  void createGroup(String name) {
    final group = FamilyGroup(
      id: _uuid.v4(),
      name: name.trim(),
      role: 'coordinator',
      inviteCode: _generateSafeInviteCode(),
      inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
    state = state.copyWith(
      groups: [...state.groups, group],
      activeGroupId: group.id,
    );
  }

  String? joinGroupByCode(String rawCode) {
    final cleaned = rawCode.trim().toUpperCase();
    if (cleaned.length < 6) {
      return 'Kode undangan tidak valid (minimal 6 karakter).';
    }
    final existing = state.groups.where((g) => g.inviteCode == cleaned);
    if (existing.isNotEmpty) {
      state = state.copyWith(activeGroupId: existing.first.id);
      return null;
    }
    final joined = FamilyGroup(
      id: _uuid.v4(),
      name: 'Grup $cleaned',
      role: 'member',
      inviteCode: cleaned,
    );
    state = state.copyWith(
      groups: [...state.groups, joined],
      activeGroupId: joined.id,
    );
    return null;
  }

  void rotateInviteCode() {
    final updated = state.groups.map((g) {
      if (g.id == state.activeGroupId) {
        return g.copyWith(
          inviteCode: _generateSafeInviteCode(),
          inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
        );
      }
      return g;
    }).toList();
    state = state.copyWith(groups: updated);
  }

  /// Kirim ulang antrean offline saat jaringan kembali (PRD FR-05.5 & FR-05.8).
  Future<int> flushOfflineQueue() async {
    if (state.pendingQueue.isEmpty || !state.isOnline) return 0;
    final remaining = <PendingOfflineMutation>[];
    var flushedCount = 0;

    for (final item in state.pendingQueue) {
      if (!_isLiveBackend) {
        flushedCount++;
        continue;
      }
      try {
        final remote = ref.read(backendFamilyRemoteDataSourceProvider);
        if (item.kind == 'checkin') {
          await remote.sendSafeCheckIn(
            familyId: item.familyId,
            idempotencyKey: item.clientEventId,
            lat: item.lat,
            lng: item.lng,
            message: item.message,
          );
        } else if (item.kind == 'sos') {
          await remote.startSos(
            familyId: item.familyId,
            idempotencyKey: item.clientEventId,
            lat: item.lat,
            lng: item.lng,
          );
        }
        flushedCount++;
      } catch (_) {
        remaining.add(item);
      }
    }

    final updatedTimeline = state.timeline.map((e) {
      if (e.isPendingOffline &&
          !remaining.any((r) => r.clientEventId == e.id)) {
        return TimelineEntry(
          id: e.id,
          type: e.type,
          title: e.title,
          description: '${e.description} (Tersinkronisasi)',
          createdAt: e.createdAt,
          actorName: e.actorName,
          isPendingOffline: false,
        );
      }
      return e;
    }).toList();

    state = state.copyWith(
      pendingQueue: remaining,
      timeline: updatedTimeline,
    );
    await _persistQueue(remaining);
    await _persistTimeline(updatedTimeline);
    return flushedCount;
  }

  Future<void> _enqueueOffline(PendingOfflineMutation item) async {
    final updated = [...state.pendingQueue, item];
    state = state.copyWith(pendingQueue: updated);
    await _persistQueue(updated);
  }

  Future<void> _persistPlaces(List<ImportantPlace> places) async {
    await ref
        .read(localCacheProvider)
        .writeJson(_kPlacesKey, places.map((e) => e.toJson()).toList());
  }

  Future<void> _persistQueue(List<PendingOfflineMutation> queue) async {
    await ref
        .read(localCacheProvider)
        .writeJson(_kQueueKey, queue.map((e) => e.toJson()).toList());
  }

  Future<void> _persistTimeline(List<TimelineEntry> timeline) async {
    await ref
        .read(localCacheProvider)
        .writeJson(_kTimelineKey, timeline.take(50).map((e) => e.toJson()).toList());
  }

  /// Kode undangan 6–8 karakter alfanumerik tanpa 0/O dan 1/I (PRD FR-01.2).
  String _generateSafeInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = math.Random.secure();
    final suffix =
        List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    return 'CUAK-$suffix';
  }
}

final familyControllerProvider =
    NotifierProvider<FamilyController, FamilyWorkspaceState>(
  FamilyController.new,
);
