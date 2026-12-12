import 'package:dio/dio.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/network/api_endpoints.dart';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/features/family_map/data/datasources/backend_family_datasource.dart';
import 'package:find_my_cuak/features/family_map/data/datasources/family_local_datasource.dart';
import 'package:find_my_cuak/features/family_map/data/repositories/family_repository_impl.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class _MockBackendDatasource extends Mock implements BackendFamilyDatasource {}

class _MockLocalDatasource extends Mock implements FamilyLocalDatasource {}

class _MockUuid extends Mock implements Uuid {}

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockBackendDatasource remote;
  late _MockLocalDatasource local;
  late _MockUuid uuid;
  late FamilyRepositoryImpl repo;

  setUp(() {
    remote = _MockBackendDatasource();
    local = _MockLocalDatasource();
    uuid = _MockUuid();
    when(() => uuid.v4()).thenReturn('evt-uuid-1');
    repo = FamilyRepositoryImpl(
      remoteDatasource: remote,
      localDatasource: local,
      uuid: uuid,
    );
  });

  group('BackendFamilyDatasource OpenAPI v0.5.0 DTOs & endpoints', () {
    late _MockDio dio;
    late BackendFamilyDatasource ds;

    setUp(() {
      dio = _MockDio();
      ds = BackendFamilyDatasource(dio);
    });

    test('listFamilies reads real invite_code, invite_expires_at, and member_count without fabricating CUAK- prefix', () async {
      final expires = DateTime.utc(2026, 12, 13, 8, 0);
      when(() => dio.get<Map<String, dynamic>>(ApiEndpoints.families))
          .thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.families),
          statusCode: 200,
          data: {
            'payload': {
              'families': [
                {
                  'id': '11111111-1111-4111-8111-111111111111',
                  'name': 'Keluarga Inti',
                  'role': 'coordinator',
                  'invite_code': 'REAL9X2K',
                  'invite_expires_at': expires.toIso8601String(),
                  'member_count': 4,
                },
              ],
            },
          },
        ),
      );

      final families = await ds.listFamilies();
      expect(families.length, 1);
      expect(families.first.inviteCode, 'REAL9X2K');
      expect(families.first.inviteExpiresAt, expires);
      expect(families.first.memberCount, 4);
    });

    test('createFamily, joinFamily, getFamilyDetail, rotateInviteCode, updateMemberRole, removeOrLeaveMember, sendFamilyPing, and getFamilyTimeline map v0.5.0 payloads', () async {
      final expires = DateTime.utc(2026, 12, 14, 8, 0);
      final joinedAt = DateTime.utc(2026, 12, 12, 6, 0);

      when(
        () => dio.post<Map<String, dynamic>>(
          ApiEndpoints.families,
          data: {'name': 'Keluarga Baru'},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.families),
          statusCode: 201,
          data: {
            'payload': {
              'id': 'fam-new',
              'name': 'Keluarga Baru',
              'role': 'coordinator',
              'invite_code': 'AB23CD45',
              'invite_expires_at': expires.toIso8601String(),
            },
          },
        ),
      );

      final created = await ds.createFamily('Keluarga Baru');
      expect(created.id, 'fam-new');
      expect(created.inviteCode, 'AB23CD45');
      expect(created.role, 'coordinator');

      when(
        () => dio.post<Map<String, dynamic>>(
          ApiEndpoints.familiesJoin,
          data: {'invite_code': 'ABCD'},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.familiesJoin),
          statusCode: 200,
          data: {
            'payload': {
              'id': 'fam-joined',
              'name': 'Grup Gabung',
              'role': 'member',
            },
          },
        ),
      );

      final joined = await ds.joinFamily('abcd');
      expect(joined.id, 'fam-joined');
      expect(joined.role, 'member');

      when(() => dio.get<Map<String, dynamic>>(ApiEndpoints.familyDetail('fam-1')))
          .thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.familyDetail('fam-1')),
          statusCode: 200,
          data: {
            'payload': {
              'id': 'fam-1',
              'name': 'Keluarga Detail',
              'invite_code': 'DET12345',
              'invite_expires_at': expires.toIso8601String(),
              'members': [
                {
                  'user_id': 'u-1',
                  'display_name': 'Siti',
                  'role': 'member',
                  'sharing_mode': 'emergency_only',
                  'joined_at': joinedAt.toIso8601String(),
                },
              ],
            },
          },
        ),
      );

      final detail = await ds.getFamilyDetail('fam-1');
      expect(detail.group.inviteCode, 'DET12345');
      expect(detail.members.length, 1);
      expect(detail.members.first.sharingMode, LocationSharingMode.emergencyOnly);
      expect(detail.members.first.joinedAt, joinedAt);

      when(
        () => dio.post<Map<String, dynamic>>(
          ApiEndpoints.familyInviteRotate('fam-1'),
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions:
              RequestOptions(path: ApiEndpoints.familyInviteRotate('fam-1')),
          statusCode: 200,
          data: {
            'payload': {
              'invite_code': 'NEW98765',
              'invite_expires_at': expires.toIso8601String(),
            },
          },
        ),
      );

      final rotated = await ds.rotateInviteCode('fam-1');
      expect(rotated.inviteCode, 'NEW98765');

      when(
        () => dio.patch<Map<String, dynamic>>(
          ApiEndpoints.familyMember('fam-1', 'u-1'),
          data: {'role': 'coordinator'},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions:
              RequestOptions(path: ApiEndpoints.familyMember('fam-1', 'u-1')),
          statusCode: 200,
          data: {
            'payload': {
              'family_id': 'fam-1',
              'user_id': 'u-1',
              'role': 'coordinator',
            },
          },
        ),
      );

      final updatedRole = await ds.updateMemberRole(
        familyId: 'fam-1',
        userId: 'u-1',
        role: 'coordinator',
      );
      expect(updatedRole, 'coordinator');

      when(
        () => dio.delete<Map<String, dynamic>>(
          ApiEndpoints.familyMember('fam-1', 'u-1'),
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions:
              RequestOptions(path: ApiEndpoints.familyMember('fam-1', 'u-1')),
          statusCode: 200,
          data: {'payload': {'status': 'deleted'}},
        ),
      );
      await ds.removeOrLeaveMember(familyId: 'fam-1', userId: 'u-1');

      when(
        () => dio.post<Map<String, dynamic>>(
          ApiEndpoints.familyPings('fam-1'),
          data: {'target_user_id': 'u-1', 'message': 'Apa kabar?'},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.familyPings('fam-1')),
          statusCode: 201,
          data: {
            'payload': {
              'id': 'ping-1',
              'family_id': 'fam-1',
              'sender_id': 'u-coord',
              'target_user_id': 'u-1',
              'message': 'Apa kabar?',
              'created_at': joinedAt.toIso8601String(),
            },
          },
        ),
      );

      final pingEntry = await ds.sendFamilyPing(
        familyId: 'fam-1',
        targetUserId: 'u-1',
        message: 'Apa kabar?',
      );
      expect(pingEntry.type, EmergencyLogType.familyPing);
      expect(pingEntry.description, 'Apa kabar?');

      when(
        () => dio.get<Map<String, dynamic>>(
          ApiEndpoints.familyTimeline('fam-1'),
          queryParameters: {'limit': 50},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions:
              RequestOptions(path: ApiEndpoints.familyTimeline('fam-1')),
          statusCode: 200,
          data: {
            'payload': {
              'events': [
                {
                  'id': 'sos-99',
                  'type': 'sos',
                  'actor_user_id': 'u-1',
                  'actor_name': 'Siti',
                  'summary': 'SOS dipicu',
                  'created_at': joinedAt.toIso8601String(),
                },
                {
                  'id': 'place-1',
                  'type': 'place_added',
                  'actor_user_id': 'u-coord',
                  'actor_name': 'Budi',
                  'summary': 'Menambah titik kumpul',
                  'created_at': joinedAt.toIso8601String(),
                  'metadata': {'place_id': 'p-1'},
                },
              ],
            },
          },
        ),
      );

      final timeline = await ds.getFamilyTimeline('fam-1');
      expect(timeline.length, 2);
      expect(timeline[0].type, EmergencyLogType.sosTriggered);
      expect(timeline[0].actorUserId, 'u-1');
      expect(timeline[1].type, EmergencyLogType.placeAdded);
      expect(timeline[1].metadata?['place_id'], 'p-1');
    });

    test('storeLocation parses accepted, duplicate, and rejected statuses from StoreLocationsResponse', () async {
      final recordedAt = DateTime.utc(2026, 12, 12, 7, 0);
      when(
        () => dio.post<Map<String, dynamic>>(
          ApiEndpoints.locations,
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.locations),
          statusCode: 200,
          data: {
            'payload': {
              'results': [
                {
                  'client_event_id': 'evt-dup',
                  'status': 'duplicate',
                },
                {
                  'client_event_id': 'evt-rej',
                  'status': 'rejected',
                  'reason': 'outside_retention_window',
                },
              ],
              'latest': null,
            },
          },
        ),
      );

      final outcome = await ds.storeLocation(
        clientEventId: 'evt-dup',
        lat: -7.78,
        lng: 110.36,
        accuracyM: 12,
        recordedAt: recordedAt,
      );
      expect(outcome.results.length, 2);
      expect(outcome.results[0].isFlushed, isTrue);
      expect(outcome.results[1].isRejected, isTrue);
      expect(outcome.results[1].reason, 'outside_retention_window');
    });
  });

  group('FamilyLocalDatasource strict demo-preview isolation & location queue', () {
    test('returns empty lists when isDemoPreview is false and cache is empty, and returns seed only when isDemoPreview is true', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);
      final localDs = FamilyLocalDatasource(cache);

      expect(localDs.loadCachedGroups(isDemoPreview: false), isEmpty);
      expect(localDs.loadCachedMembers(isDemoPreview: false), isEmpty);
      expect(localDs.loadTimeline(isDemoPreview: false), isEmpty);

      expect(localDs.loadCachedGroups(isDemoPreview: true), isNotEmpty);
      expect(localDs.loadCachedMembers(isDemoPreview: true), isNotEmpty);
      expect(localDs.loadTimeline(isDemoPreview: true), isNotEmpty);
    });

    test('saveCachedGroups/Members persist cleanly and loadPendingQueue allows empty familyId only for location kind', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);
      final localDs = FamilyLocalDatasource(cache);

      await localDs.saveCachedGroups([
        const FamilyGroup(
          id: 'g-real',
          name: 'Grup Asli',
          role: 'coordinator',
          inviteCode: 'REAL1234',
          memberCount: 3,
        ),
      ]);
      final loadedGroups = localDs.loadCachedGroups(isDemoPreview: false);
      expect(loadedGroups.length, 1);
      expect(loadedGroups.first.memberCount, 3);

      await localDs.savePendingQueue([
        PendingOfflineMutation(
          clientEventId: 'loc-1',
          kind: 'location',
          familyId: '',
          createdAt: DateTime.utc(2026, 12, 12),
          lat: -7.7,
          lng: 110.3,
        ),
        PendingOfflineMutation(
          clientEventId: 'chk-invalid',
          kind: 'checkin',
          familyId: '',
          createdAt: DateTime.utc(2026, 12, 12),
        ),
      ]);
      final queue = localDs.loadPendingQueue();
      expect(queue.length, 1);
      expect(queue.first.clientEventId, 'loc-1');
    });
  });

  group('FamilyRepositoryImpl remote delegation & failure mapping', () {
    test('listFamilies returns Right on success and maps DioException to Failure', () async {
      const group = FamilyGroup(
        id: '11111111',
        name: 'Keluarga',
        role: 'coordinator',
        inviteCode: 'CUAK-1111',
      );
      when(() => remote.listFamilies()).thenAnswer((_) async => [group]);

      final ok = await repo.listFamilies();
      expect(ok.isRight(), isTrue);
      expect(ok.getOrElse((_) => []), [group]);

      when(() => remote.listFamilies()).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/api/v1/families'),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      final err = await repo.listFamilies();
      expect(err.isLeft(), isTrue);
      err.fold(
        (failure) => expect(failure, isA<NetworkFailure>()),
        (_) => fail('Expected Left'),
      );
    });

    test('BackendFamilyDatasource -> FamilyRepositoryImpl maps 403, 409, and 429 DioExceptions to ForbiddenFailure, ConflictFailure, and RateLimitFailure', () async {
      final mockDio = _MockDio();
      final ds = BackendFamilyDatasource(mockDio);
      final realRepo = FamilyRepositoryImpl(
        remoteDatasource: ds,
        localDatasource: local,
        uuid: uuid,
      );

      DioException badResp(String path, int code, String msg) {
        return DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.badResponse,
          response: Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: path),
            statusCode: code,
            data: {
              'payload': {
                'error': {'code': code, 'message': msg},
              },
            },
          ),
        );
      }

      when(
        () => mockDio.post<Map<String, dynamic>>(
          ApiEndpoints.familyInviteRotate('fam-1'),
        ),
      ).thenThrow(
        badResp(ApiEndpoints.familyInviteRotate('fam-1'), 403, 'Bukan koordinator'),
      );
      final res403 = await realRepo.rotateInviteCode('fam-1');
      res403.fold(
        (f) => expect(f, isA<ForbiddenFailure>()),
        (_) => fail('Expected ForbiddenFailure'),
      );

      when(
        () => mockDio.patch<Map<String, dynamic>>(
          ApiEndpoints.familyMember('fam-1', 'u-1'),
          data: {'role': 'member'},
        ),
      ).thenThrow(
        badResp(
          ApiEndpoints.familyMember('fam-1', 'u-1'),
          409,
          'Tidak bisa menurunkan koordinator terakhir',
        ),
      );
      final res409 = await realRepo.updateMemberRole(
        familyId: 'fam-1',
        userId: 'u-1',
        role: 'member',
      );
      res409.fold(
        (f) => expect(f, isA<ConflictFailure>()),
        (_) => fail('Expected ConflictFailure'),
      );

      when(
        () => mockDio.post<Map<String, dynamic>>(
          ApiEndpoints.familiesJoin,
          data: {'invite_code': 'ABCD1234'},
        ),
      ).thenThrow(
        badResp(ApiEndpoints.familiesJoin, 429, 'Terlalu banyak percobaan'),
      );
      final res429 = await realRepo.joinFamily('ABCD1234');
      res429.fold(
        (f) => expect(f, isA<RateLimitFailure>()),
        (_) => fail('Expected RateLimitFailure'),
      );
    });

    test('getFamilyMap, sendSafeCheckIn, startSos, resolveSos forward params', () async {
      const member = FamilyMember(
        userId: 'u1',
        displayName: 'Budi',
        role: 'coordinator',
        sosActive: false,
        safetyStatus: 'safe',
        locationFreshness: 'fresh',
      );
      when(() => remote.getFamilyMap('f1')).thenAnswer((_) async => [member]);
      when(
        () => remote.sendSafeCheckIn(
          familyId: 'f1',
          idempotencyKey: 'k1',
          lat: -7.7,
          lng: 110.3,
          message: 'Aman',
        ),
      ).thenAnswer((_) async => 'chk-1');
      when(
        () => remote.startSos(
          familyId: 'f1',
          idempotencyKey: 'k2',
          lat: -7.7,
          lng: 110.3,
        ),
      ).thenAnswer((_) async => 'sos-1');
      when(() => remote.resolveSos(sosId: 'sos-1', idempotencyKey: 'k3'))
          .thenAnswer((_) async {});

      final mapRes = await repo.getFamilyMap('f1');
      expect(mapRes.getOrElse((_) => []), [member]);

      final chkRes = await repo.sendSafeCheckIn(
        familyId: 'f1',
        idempotencyKey: 'k1',
        lat: -7.7,
        lng: 110.3,
        message: 'Aman',
      );
      expect(chkRes.getOrElse((_) => ''), 'chk-1');

      final sosRes = await repo.startSos(
        familyId: 'f1',
        idempotencyKey: 'k2',
        lat: -7.7,
        lng: 110.3,
      );
      expect(sosRes.getOrElse((_) => ''), 'sos-1');

      final resolveRes = await repo.resolveSos(
        sosId: 'sos-1',
        idempotencyKey: 'k3',
      );
      expect(resolveRes.isRight(), isTrue);
    });

    test('flushMutation routes checkin, sos, and location (accepted/duplicate/rejected) properly', () async {
      final now = DateTime.utc(2026, 12, 12, 5, 0);
      when(
        () => remote.sendSafeCheckIn(
          familyId: 'f1',
          idempotencyKey: 'e1',
          lat: -7.7,
          lng: 110.3,
          message: 'OK',
        ),
      ).thenAnswer((_) async => 'e1');
      when(
        () => remote.startSos(
          familyId: 'f1',
          idempotencyKey: 'e2',
          lat: -7.7,
          lng: 110.3,
        ),
      ).thenAnswer((_) async => 'e2');
      when(
        () => remote.storeLocation(
          clientEventId: 'e3',
          lat: -7.7,
          lng: 110.3,
          accuracyM: 15,
          recordedAt: now,
          batteryPct: 80,
        ),
      ).thenAnswer(
        (_) async => const StoreLocationsOutcome(
          results: [
            LocationStoreResult(clientEventId: 'e3', status: 'accepted'),
          ],
        ),
      );
      when(
        () => remote.storeLocation(
          clientEventId: 'e3-rej',
          lat: -7.7,
          lng: 110.3,
          accuracyM: 15,
          recordedAt: now,
          batteryPct: 80,
        ),
      ).thenAnswer(
        (_) async => const StoreLocationsOutcome(
          results: [
            LocationStoreResult(
              clientEventId: 'e3-rej',
              status: 'rejected',
              reason: 'outside_retention_window',
            ),
          ],
        ),
      );

      final r1 = await repo.flushMutation(
        PendingOfflineMutation(
          clientEventId: 'e1',
          kind: 'checkin',
          familyId: 'f1',
          createdAt: now,
          lat: -7.7,
          lng: 110.3,
          message: 'OK',
        ),
      );
      final r2 = await repo.flushMutation(
        PendingOfflineMutation(
          clientEventId: 'e2',
          kind: 'sos',
          familyId: 'f1',
          createdAt: now,
          lat: -7.7,
          lng: 110.3,
        ),
      );
      final r3 = await repo.flushMutation(
        PendingOfflineMutation(
          clientEventId: 'e3',
          kind: 'location',
          familyId: 'f1',
          createdAt: now,
          lat: -7.7,
          lng: 110.3,
          accuracyM: 15,
          batteryPct: 80,
        ),
      );
      final r3Rejected = await repo.flushMutation(
        PendingOfflineMutation(
          clientEventId: 'e3-rej',
          kind: 'location',
          familyId: 'f1',
          createdAt: now,
          lat: -7.7,
          lng: 110.3,
          accuracyM: 15,
          batteryPct: 80,
        ),
      );
      final rUnknown = await repo.flushMutation(
        PendingOfflineMutation(
          clientEventId: 'e4',
          kind: 'unknown',
          familyId: 'f1',
          createdAt: now,
        ),
      );

      expect(r1.isRight(), isTrue);
      expect(r2.isRight(), isTrue);
      expect(r3.isRight(), isTrue);
      expect(r3Rejected.isRight(), isTrue);
      expect(rUnknown.isLeft(), isTrue);
    });
  });

  group('Local group operations & invite code generation', () {
    test('joinLocalGroupByCode validates length (4..16), matches existing, and joins new', () {
      const existing = FamilyGroup(
        id: 'g1',
        name: 'Keluarga Santoso',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      );

      final invalid = repo.joinLocalGroupByCode('ABC', [existing]);
      expect(invalid.group, isNull);
      expect(invalid.error, isNotNull);

      final shortValid = repo.joinLocalGroupByCode('ABCD', [existing]);
      expect(shortValid.error, isNull);
      expect(shortValid.group?.inviteCode, 'ABCD');

      final matched = repo.joinLocalGroupByCode(' cuak-7842 ', [existing]);
      expect(matched.error, isNull);
      expect(matched.group?.id, 'g1');

      final joined = repo.joinLocalGroupByCode('cuak-9999', [existing]);
      expect(joined.error, isNull);
      expect(joined.group?.inviteCode, 'CUAK-9999');
      expect(joined.group?.role, 'member');

      final deepLink = repo.joinLocalGroupByCode(
        'https://cuak.app/join/cuak-7842',
        [existing],
      );
      expect(deepLink.error, isNull);
      expect(deepLink.group?.id, 'g1');

      final punctuation = repo.joinLocalGroupByCode('!!!!!!', [existing]);
      expect(punctuation.group, isNull);
      expect(punctuation.error, isNotNull);

      final foreignUrl = repo.joinLocalGroupByCode(
        'https://evil.example/join/CUAK-7842',
        [existing],
      );
      expect(foreignUrl.group, isNull);
      expect(foreignUrl.error, isNotNull);
    });

    test('rotateLocalInviteCode generates unambiguous codes without 0/O/1/I', () {
      const group = FamilyGroup(
        id: 'g1',
        name: 'Keluarga',
        role: 'coordinator',
        inviteCode: 'CUAK-7842',
      );
      for (var i = 0; i < 25; i++) {
        final rotated = repo.rotateLocalInviteCode(group);
        expect(rotated.inviteCode, startsWith('CUAK-'));
        expect(rotated.inviteCode.length, 9);
        final suffix = rotated.inviteCode.substring(5);
        expect(suffix.contains(RegExp(r'[0O1I]')), isFalse);
      }
    });
  });

  group('Enum API mappers', () {
    test('LocationSharingMode maps snake_case API values accurately', () {
      expect(LocationSharingMode.always.apiValue, 'always');
      expect(LocationSharingMode.emergencyOnly.apiValue, 'emergency_only');
      expect(LocationSharingMode.paused.apiValue, 'paused');

      expect(
        LocationSharingMode.fromApi('emergency_only'),
        LocationSharingMode.emergencyOnly,
      );
      expect(LocationSharingMode.fromApi('paused'), LocationSharingMode.paused);
      expect(LocationSharingMode.fromApi('always'), LocationSharingMode.always);
    });

    test('EmergencyLogType.fromApi maps all 5 timeline event types including place_added', () {
      expect(EmergencyLogType.fromApi('sos'), EmergencyLogType.sosTriggered);
      expect(
        EmergencyLogType.fromApi('sos_resolved'),
        EmergencyLogType.sosResolved,
      );
      expect(EmergencyLogType.fromApi('checkin'), EmergencyLogType.safeCheckIn);
      expect(EmergencyLogType.fromApi('ping'), EmergencyLogType.familyPing);
      expect(
        EmergencyLogType.fromApi('place_added'),
        EmergencyLogType.placeAdded,
      );
    });
  });
}
