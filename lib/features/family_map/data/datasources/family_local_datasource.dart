import '../../../../core/storage/local_cache_service.dart';
import '../../domain/entities/family_entities.dart';
import '../demo_family_seed.dart';

class FamilyLocalDatasource {
  FamilyLocalDatasource(this._cache);

  final LocalCacheService _cache;

  static const _kGroupsKey = 'cuak_cached_groups';
  static const _kMembersKey = 'cuak_cached_members';
  static const _kQueueKey = 'cuak_offline_queue';
  static const _kTimelineKey = 'cuak_timeline_events';
  static const _kSharingModeKey = 'cuak_sharing_mode';

  List<FamilyGroup> loadCachedGroups({bool isDemoPreview = false}) {
    final savedGroupsRaw = _cache.readJson(_kGroupsKey);
    if (savedGroupsRaw is List) {
      final parsed = <FamilyGroup>[];
      for (final raw in savedGroupsRaw) {
        if (raw is! Map) continue;
        try {
          final group = FamilyGroup.fromJson(Map<String, dynamic>.from(raw));
          if (group.id.isNotEmpty) {
            parsed.add(group);
          }
        } catch (_) {
          // Lewati elemen cache grup yang korup.
        }
      }
      return parsed;
    }
    return isDemoPreview ? DemoFamilySeed.initialGroups() : <FamilyGroup>[];
  }

  Future<void> saveCachedGroups(List<FamilyGroup> groups) async {
    await _cache.writeJson(
      _kGroupsKey,
      groups.map((e) => e.toJson()).toList(),
    );
  }

  List<FamilyMember> loadCachedMembers({bool isDemoPreview = false}) {
    final savedMembersRaw = _cache.readJson(_kMembersKey);
    if (savedMembersRaw is List) {
      final parsed = <FamilyMember>[];
      for (final raw in savedMembersRaw) {
        if (raw is! Map) continue;
        try {
          final member = FamilyMember.fromJson(Map<String, dynamic>.from(raw));
          if (member.userId.isNotEmpty) {
            parsed.add(member);
          }
        } catch (_) {
          // Lewati elemen cache anggota yang korup.
        }
      }
      return parsed;
    }
    return isDemoPreview
        ? DemoFamilySeed.initialMembers(DateTime.now())
        : <FamilyMember>[];
  }

  Future<void> saveCachedMembers(List<FamilyMember> members) async {
    await _cache.writeJson(
      _kMembersKey,
      members.map((e) => e.toJson()).toList(),
    );
  }

  List<TimelineEntry> loadTimeline({bool isDemoPreview = false}) {
    final savedTimelineRaw = _cache.readJson(_kTimelineKey);
    if (savedTimelineRaw is List) {
      final parsed = <TimelineEntry>[];
      for (final raw in savedTimelineRaw) {
        if (raw is! Map) continue;
        try {
          parsed.add(TimelineEntry.fromJson(Map<String, dynamic>.from(raw)));
        } catch (_) {
          // Lewati elemen cache timeline yang korup.
        }
      }
      return parsed;
    }
    return isDemoPreview
        ? DemoFamilySeed.initialTimeline(DateTime.now())
        : <TimelineEntry>[];
  }

  Future<void> saveTimeline(List<TimelineEntry> timeline) async {
    await _cache.writeJson(
      _kTimelineKey,
      timeline.take(50).map((e) => e.toJson()).toList(),
    );
  }

  LocationSharingMode loadSharingMode() {
    return LocationSharingMode.fromApi(_cache.readString(_kSharingModeKey));
  }

  Future<void> saveSharingMode(LocationSharingMode mode) async {
    await _cache.writeString(_kSharingModeKey, mode.apiValue);
  }

  List<PendingOfflineMutation> loadPendingQueue() {
    final savedQueueRaw = _cache.readJson(_kQueueKey);
    if (savedQueueRaw is List) {
      final parsed = <PendingOfflineMutation>[];
      for (final raw in savedQueueRaw) {
        if (raw is! Map) continue;
        try {
          final item = PendingOfflineMutation.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (item.clientEventId.isEmpty ||
              item.kind.isEmpty ||
              (item.familyId.isEmpty && item.kind != 'location')) {
            continue;
          }
          parsed.add(item);
        } catch (_) {
          // Lewati elemen antrean offline yang korup.
        }
      }
      return parsed;
    }
    return <PendingOfflineMutation>[];
  }

  Future<void> savePendingQueue(List<PendingOfflineMutation> queue) async {
    await _cache.writeJson(
      _kQueueKey,
      queue.map((e) => e.toJson()).toList(),
    );
  }
}
