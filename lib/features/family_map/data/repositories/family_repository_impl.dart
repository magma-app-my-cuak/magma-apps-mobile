import 'dart:math' as math;
import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/family_entities.dart';
import '../../domain/repositories/family_repository.dart';
import '../datasources/backend_family_datasource.dart';
import '../datasources/family_local_datasource.dart';

class FamilyRepositoryImpl implements FamilyRepository {
  FamilyRepositoryImpl({
    required BackendFamilyDatasource remoteDatasource,
    required FamilyLocalDatasource localDatasource,
    Uuid? uuid,
  })  : _remote = remoteDatasource,
        _local = localDatasource,
        _uuid = uuid ?? const Uuid();

  final BackendFamilyDatasource _remote;
  final FamilyLocalDatasource _local;
  final Uuid _uuid;

  @override
  List<FamilyGroup> loadCachedGroups({bool isDemoPreview = false}) =>
      _local.loadCachedGroups(isDemoPreview: isDemoPreview);

  @override
  Future<void> saveCachedGroups(List<FamilyGroup> groups) =>
      _local.saveCachedGroups(groups);

  @override
  List<FamilyMember> loadCachedMembers({bool isDemoPreview = false}) =>
      _local.loadCachedMembers(isDemoPreview: isDemoPreview);

  @override
  Future<void> saveCachedMembers(List<FamilyMember> members) =>
      _local.saveCachedMembers(members);

  @override
  List<TimelineEntry> loadTimeline({bool isDemoPreview = false}) =>
      _local.loadTimeline(isDemoPreview: isDemoPreview);

  @override
  Future<void> saveTimeline(List<TimelineEntry> timeline) =>
      _local.saveTimeline(timeline);

  @override
  LocationSharingMode loadSharingMode() => _local.loadSharingMode();

  @override
  Future<void> saveSharingMode(LocationSharingMode mode) =>
      _local.saveSharingMode(mode);

  @override
  List<PendingOfflineMutation> loadPendingQueue() => _local.loadPendingQueue();

  @override
  Future<void> savePendingQueue(List<PendingOfflineMutation> queue) =>
      _local.savePendingQueue(queue);

  @override
  Future<Either<Failure, List<FamilyGroup>>> listFamilies() async {
    try {
      return Right(await _remote.listFamilies());
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, FamilyGroup>> createFamily(String name) async {
    try {
      return Right(await _remote.createFamily(name));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, FamilyGroup>> joinFamily(String inviteCode) async {
    try {
      return Right(await _remote.joinFamily(inviteCode));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, FamilyDetail>> getFamilyDetail(String familyId) async {
    try {
      return Right(await _remote.getFamilyDetail(familyId));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, InviteRotationResult>> rotateInviteCode(
    String familyId,
  ) async {
    try {
      return Right(await _remote.rotateInviteCode(familyId));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, String>> updateMemberRole({
    required String familyId,
    required String userId,
    required String role,
  }) async {
    try {
      return Right(
        await _remote.updateMemberRole(
          familyId: familyId,
          userId: userId,
          role: role,
        ),
      );
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, void>> removeOrLeaveMember({
    required String familyId,
    required String userId,
  }) async {
    try {
      await _remote.removeOrLeaveMember(familyId: familyId, userId: userId);
      return const Right(null);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, List<FamilyMember>>> getFamilyMap(
    String familyId, {
    String? contextId,
  }) async {
    try {
      return Right(
        await _remote.getFamilyMap(familyId, contextId: contextId),
      );
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, TimelineEntry>> sendFamilyPing({
    required String familyId,
    String? targetUserId,
    String? message,
  }) async {
    try {
      return Right(
        await _remote.sendFamilyPing(
          familyId: familyId,
          targetUserId: targetUserId,
          message: message,
        ),
      );
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, List<TimelineEntry>>> getFamilyTimeline(
    String familyId, {
    int limit = 50,
  }) async {
    try {
      return Right(await _remote.getFamilyTimeline(familyId, limit: limit));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, StoreLocationsOutcome>> storeLocation({
    required String clientEventId,
    required double lat,
    required double lng,
    required double accuracyM,
    required DateTime recordedAt,
    int? batteryPct,
  }) async {
    try {
      final outcome = await _remote.storeLocation(
        clientEventId: clientEventId,
        lat: lat,
        lng: lng,
        accuracyM: accuracyM,
        recordedAt: recordedAt,
        batteryPct: batteryPct,
      );
      return Right(outcome);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, String>> sendSafeCheckIn({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
    String? message,
    String? contextId,
  }) async {
    try {
      final id = await _remote.sendSafeCheckIn(
        familyId: familyId,
        idempotencyKey: idempotencyKey,
        lat: lat,
        lng: lng,
        message: message,
        contextId: contextId,
      );
      return Right(id);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, String>> startSos({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
  }) async {
    try {
      final id = await _remote.startSos(
        familyId: familyId,
        idempotencyKey: idempotencyKey,
        lat: lat,
        lng: lng,
      );
      return Right(id);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, void>> resolveSos({
    required String sosId,
    required String idempotencyKey,
  }) async {
    try {
      await _remote.resolveSos(
        sosId: sosId,
        idempotencyKey: idempotencyKey,
      );
      return const Right(null);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, void>> flushMutation(
    PendingOfflineMutation mutation,
  ) async {
    switch (mutation.kind) {
      case 'checkin':
        final res = await sendSafeCheckIn(
          familyId: mutation.familyId,
          idempotencyKey: mutation.clientEventId,
          lat: mutation.lat,
          lng: mutation.lng,
          message: mutation.message,
        );
        return res.map((_) {});
      case 'sos':
        final res = await startSos(
          familyId: mutation.familyId,
          idempotencyKey: mutation.clientEventId,
          lat: mutation.lat,
          lng: mutation.lng,
        );
        return res.map((_) {});
      case 'location':
        if (mutation.lat == null || mutation.lng == null) {
          // Mutasi lokasi tanpa koordinat tidak akan pernah valid; keluarkan dari antrean.
          return const Right(null);
        }
        final res = await storeLocation(
          clientEventId: mutation.clientEventId,
          lat: mutation.lat!,
          lng: mutation.lng!,
          accuracyM: mutation.accuracyM ?? 20,
          recordedAt: mutation.createdAt,
          batteryPct: mutation.batteryPct,
        );
        // Baik accepted, duplicate, maupun rejected permanen dari server harus
        // mengeluarkan item dari antrean agar tidak memblokir antrean selamanya.
        return res.map((_) {});
      default:
        return Left(
          ValidationFailure('Jenis mutasi tidak dikenal: ${mutation.kind}'),
        );
    }
  }

  @override
  ({String? code, String? error}) extractAndValidateInviteCode(
    String rawCode,
  ) {
    var extracted = rawCode.trim();
    final cuakJoinPrefix = RegExp(
      r'^https?://cuak\.app/join/',
      caseSensitive: false,
    );
    if (cuakJoinPrefix.hasMatch(extracted)) {
      extracted = extracted.replaceFirst(cuakJoinPrefix, '');
      final qIdx = extracted.indexOf('?');
      if (qIdx != -1) {
        extracted = extracted.substring(0, qIdx);
      }
      extracted = extracted.replaceAll(RegExp(r'/+$'), '');
    }

    final cleaned = extracted.trim().toUpperCase();
    if (cleaned.length < 4 || cleaned.length > 16) {
      return (
        code: null,
        error: 'Kode undangan harus 4–16 karakter.',
      );
    }
    if (!RegExp(r'^[A-Z0-9][A-Z0-9-]*[A-Z0-9]$').hasMatch(cleaned)) {
      return (
        code: null,
        error:
            'Kode undangan hanya boleh berisi huruf, angka, dan tanda hubung (contoh: CUAK-7842).',
      );
    }
    return (code: cleaned, error: null);
  }

  @override
  FamilyGroup createLocalGroup(String name) {
    return FamilyGroup(
      id: _uuid.v4(),
      name: name.trim(),
      role: 'coordinator',
      inviteCode: _generateSafeInviteCode(),
      inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  @override
  ({FamilyGroup? group, String? error}) joinLocalGroupByCode(
    String rawCode,
    List<FamilyGroup> currentGroups,
  ) {
    final validated = extractAndValidateInviteCode(rawCode);
    if (validated.error != null || validated.code == null) {
      return (group: null, error: validated.error);
    }
    final cleaned = validated.code!;
    final existing = currentGroups.where((g) => g.inviteCode == cleaned);
    if (existing.isNotEmpty) {
      return (group: existing.first, error: null);
    }
    final joined = FamilyGroup(
      id: _uuid.v4(),
      name: 'Grup $cleaned',
      role: 'member',
      inviteCode: cleaned,
    );
    return (group: joined, error: null);
  }

  @override
  FamilyGroup rotateLocalInviteCode(FamilyGroup group) {
    return group.copyWith(
      inviteCode: _generateSafeInviteCode(),
      inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  @override
  String newEventId() => _uuid.v4();

  /// Kode undangan 6–8 karakter alfanumerik tanpa 0/O dan 1/I (PRD FR-01.2).
  String _generateSafeInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = math.Random.secure();
    final suffix =
        List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    return 'CUAK-$suffix';
  }
}
