import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failures.dart';
import '../entities/family_entities.dart';

abstract class FamilyRepository {
  // Local cache + preview-only seed fallback
  List<FamilyGroup> loadCachedGroups({bool isDemoPreview = false});
  Future<void> saveCachedGroups(List<FamilyGroup> groups);
  List<FamilyMember> loadCachedMembers({bool isDemoPreview = false});
  Future<void> saveCachedMembers(List<FamilyMember> members);
  List<TimelineEntry> loadTimeline({bool isDemoPreview = false});
  Future<void> saveTimeline(List<TimelineEntry> timeline);
  LocationSharingMode loadSharingMode();
  Future<void> saveSharingMode(LocationSharingMode mode);
  List<PendingOfflineMutation> loadPendingQueue();
  Future<void> savePendingQueue(List<PendingOfflineMutation> queue);

  // Remote OpenAPI v0.5.0 endpoints
  Future<Either<Failure, List<FamilyGroup>>> listFamilies();
  Future<Either<Failure, FamilyGroup>> createFamily(String name);
  Future<Either<Failure, FamilyGroup>> joinFamily(String inviteCode);
  Future<Either<Failure, FamilyDetail>> getFamilyDetail(String familyId);
  Future<Either<Failure, InviteRotationResult>> rotateInviteCode(
    String familyId,
  );
  Future<Either<Failure, String>> updateMemberRole({
    required String familyId,
    required String userId,
    required String role,
  });
  Future<Either<Failure, void>> removeOrLeaveMember({
    required String familyId,
    required String userId,
  });
  Future<Either<Failure, List<FamilyMember>>> getFamilyMap(
    String familyId, {
    String? contextId,
  });
  Future<Either<Failure, TimelineEntry>> sendFamilyPing({
    required String familyId,
    String? targetUserId,
    String? message,
  });
  Future<Either<Failure, List<TimelineEntry>>> getFamilyTimeline(
    String familyId, {
    int limit = 50,
  });
  Future<Either<Failure, StoreLocationsOutcome>> storeLocation({
    required String clientEventId,
    required double lat,
    required double lng,
    required double accuracyM,
    required DateTime recordedAt,
    int? batteryPct,
  });
  Future<Either<Failure, String>> sendSafeCheckIn({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
    String? message,
    String? contextId,
  });
  Future<Either<Failure, String>> startSos({
    required String familyId,
    required String idempotencyKey,
    double? lat,
    double? lng,
  });
  Future<Either<Failure, void>> resolveSos({
    required String sosId,
    required String idempotencyKey,
  });
  Future<Either<Failure, void>> flushMutation(PendingOfflineMutation mutation);

  // Invite code validation & offline/demo group helpers
  ({String? code, String? error}) extractAndValidateInviteCode(String rawCode);
  FamilyGroup createLocalGroup(String name);
  ({FamilyGroup? group, String? error}) joinLocalGroupByCode(
    String rawCode,
    List<FamilyGroup> currentGroups,
  );
  FamilyGroup rotateLocalInviteCode(FamilyGroup group);
  String newEventId();
}
