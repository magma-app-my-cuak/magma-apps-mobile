import 'dart:async';
import 'package:find_my_cuak/app/di/repository_providers.dart';
import 'package:find_my_cuak/core/error/failures.dart';
import 'package:find_my_cuak/core/network/connectivity_gateway.dart';
import 'package:find_my_cuak/features/auth/domain/entities/auth_session.dart';
import 'package:find_my_cuak/features/auth/domain/repositories/auth_repository.dart';
import 'package:find_my_cuak/features/auth/presentation/providers/auth_provider.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/family_map/domain/repositories/family_repository.dart';
import 'package:find_my_cuak/features/family_map/presentation/providers/offline_sync_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockFamilyRepository extends Mock implements FamilyRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeConnectivityGateway implements ConnectivityGateway {
  final controller = StreamController<bool>.broadcast();
  bool online = true;

  @override
  Stream<bool> get onConnectivityChanged => controller.stream;

  @override
  Future<bool> checkOnline() async => online;

  void emit(bool isOnline) {
    online = isOnline;
    controller.add(isOnline);
  }

  Future<void> dispose() => controller.close();
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      PendingOfflineMutation(
        clientEventId: 'fallback',
        kind: 'checkin',
        familyId: 'f1',
        createdAt: DateTime(2026, 12, 12),
      ),
    );
  });

  test('OfflineSyncController handles offline transition, enqueue, reconnect auto-flush, and partial failure retention', () async {
    final repo = _MockFamilyRepository();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    when(() => repo.loadPendingQueue()).thenReturn([]);
    when(() => repo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'Budi',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(repo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    // Ensure authControllerProvider is mounted and resolved
    await container.read(authControllerProvider.future);
    final initial = container.read(offlineSyncControllerProvider);
    expect(initial.isOnline, isTrue);
    expect(initial.pendingQueue, isEmpty);

    // Go offline
    connectivity.emit(false);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(offlineSyncControllerProvider).isOnline, isFalse);

    final m1 = PendingOfflineMutation(
      clientEventId: 'evt-ok',
      kind: 'checkin',
      familyId: 'f1',
      createdAt: DateTime(2026, 12, 12),
    );
    final m2 = PendingOfflineMutation(
      clientEventId: 'evt-fail',
      kind: 'sos',
      familyId: 'f1',
      createdAt: DateTime(2026, 12, 12),
    );

    final notifier = container.read(offlineSyncControllerProvider.notifier);
    await notifier.enqueue(m1);
    await notifier.enqueue(m2);
    expect(container.read(offlineSyncControllerProvider).pendingQueue.length, 2);

    // Mock partial flush: m1 succeeds, m2 fails
    when(() => repo.flushMutation(m1)).thenAnswer((_) async => const Right(null));
    when(() => repo.flushMutation(m2))
        .thenAnswer((_) async => const Left(NetworkFailure()));

    // Wait for auth provider to resolve before reconnect flush
    await Future<void>.delayed(const Duration(milliseconds: 10));
    connectivity.emit(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final afterFlush = container.read(offlineSyncControllerProvider);
    expect(afterFlush.isOnline, isTrue);
    expect(afterFlush.pendingQueue.length, 1);
    expect(afterFlush.pendingQueue.first.clientEventId, 'evt-fail');
  });

  test('OfflineSyncController.flushQueue preserves concurrently enqueued items (no lost-update race)', () async {
    final repo = _MockFamilyRepository();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway();

    final m1 = PendingOfflineMutation(
      clientEventId: 'evt-1',
      kind: 'checkin',
      familyId: 'f1',
      createdAt: DateTime(2026, 12, 12),
    );
    final m2 = PendingOfflineMutation(
      clientEventId: 'evt-2-concurrent',
      kind: 'sos',
      familyId: 'f1',
      createdAt: DateTime(2026, 12, 12),
    );

    when(() => repo.loadPendingQueue()).thenReturn([m1]);
    when(() => repo.savePendingQueue(any())).thenAnswer((_) async {});
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => AuthSession(
        accessToken: 'jwt',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        isOfflinePreview: false,
        displayName: 'Budi',
      ),
    );

    final flushCompleter = Completer<Either<Failure, void>>();
    when(() => repo.flushMutation(m1))
        .thenAnswer((_) => flushCompleter.future);

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(repo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    await container.read(authControllerProvider.future);
    final notifier = container.read(offlineSyncControllerProvider.notifier);

    final flushFuture = notifier.flushQueue();
    await Future<void>.delayed(Duration.zero);

    // Concurrent enqueue while m1 flush is still in flight
    await notifier.enqueue(m2);
    flushCompleter.complete(const Right(null));
    final result = await flushFuture;

    expect(result.flushedCount, 1);
    expect(result.flushedIds, {'evt-1'});
    final state = container.read(offlineSyncControllerProvider);
    expect(state.isFlushing, isFalse);
    expect(state.pendingQueue.map((e) => e.clientEventId).toList(), [
      'evt-2-concurrent',
    ]);
  });

  test('OfflineSyncController checks initial connectivity safely on cold start', () async {
    final repo = _MockFamilyRepository();
    final authRepo = _MockAuthRepository();
    final connectivity = _FakeConnectivityGateway()..online = false;

    when(() => repo.loadPendingQueue()).thenReturn([]);
    when(() => authRepo.restoreSession()).thenAnswer((_) async => null);

    final container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(repo),
        connectivityGatewayProvider.overrideWithValue(connectivity),
        authRepositoryProvider.overrideWithValue(authRepo),
      ],
    );
    addTearDown(() async {
      await connectivity.dispose();
      container.dispose();
    });

    container.read(offlineSyncControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(offlineSyncControllerProvider).isOnline, isFalse);
  });
}
