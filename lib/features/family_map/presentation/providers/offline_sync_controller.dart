import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/family_entities.dart';

class OfflineSyncState {
  const OfflineSyncState({
    required this.pendingQueue,
    required this.isOnline,
    this.isFlushing = false,
  });

  final List<PendingOfflineMutation> pendingQueue;
  final bool isOnline;
  final bool isFlushing;

  OfflineSyncState copyWith({
    List<PendingOfflineMutation>? pendingQueue,
    bool? isOnline,
    bool? isFlushing,
  }) {
    return OfflineSyncState(
      pendingQueue: pendingQueue ?? this.pendingQueue,
      isOnline: isOnline ?? this.isOnline,
      isFlushing: isFlushing ?? this.isFlushing,
    );
  }
}

class OfflineSyncController extends Notifier<OfflineSyncState> {
  int _authEpoch = 0;
  bool _disposed = false;
  bool _sawAuthSession = false;
  bool _loggedOutOnce = false;
  String? _lastAccessToken;
  bool? _lastOfflinePreview;

  @override
  OfflineSyncState build() {
    _disposed = false;
    final repo = ref.read(familyRepositoryProvider);
    final queue = repo.loadPendingQueue();
    final connectivity = ref.read(connectivityGatewayProvider);

    final initialAuth = ref.read(authControllerProvider).valueOrNull;
    _sawAuthSession = initialAuth != null;
    _loggedOutOnce = false;
    _lastAccessToken = initialAuth?.accessToken;
    _lastOfflinePreview = initialAuth?.isOfflinePreview;

    var connectivityEventSeen = false;
    final sub = connectivity.onConnectivityChanged.listen((connected) {
      connectivityEventSeen = true;
      state = state.copyWith(isOnline: connected);
      if (connected && state.pendingQueue.isNotEmpty) {
        flushQueue();
      }
    });

    Future.microtask(() async {
      try {
        final online = await connectivity.checkOnline();
        if (_disposed || connectivityEventSeen) return;
        if (online != state.isOnline) {
          state = state.copyWith(isOnline: online);
          if (online && state.pendingQueue.isNotEmpty) {
            flushQueue();
          }
        }
      } catch (_) {
        // Abaikan jika plugin konektivitas belum tersedia pada test environment.
      }
    });

    ref.listen<AsyncValue<AuthSession?>>(authControllerProvider, (prev, next) {
      if (next is! AsyncData<AuthSession?>) return;
      final nextSession = next.valueOrNull;
      if (nextSession == null) {
        if (_sawAuthSession || prev?.valueOrNull != null) {
          _authEpoch++;
          _sawAuthSession = false;
          _loggedOutOnce = true;
          _lastAccessToken = null;
          _lastOfflinePreview = null;
          state = OfflineSyncState(
            pendingQueue: const [],
            isOnline: state.isOnline,
            isFlushing: false,
          );
        }
        return;
      }

      final sessionChanged = _loggedOutOnce ||
          !_sawAuthSession ||
          _lastAccessToken != nextSession.accessToken ||
          _lastOfflinePreview != nextSession.isOfflinePreview;

      if (sessionChanged) {
        _authEpoch++;
        _loggedOutOnce = false;
        state = OfflineSyncState(
          pendingQueue: repo.loadPendingQueue(),
          isOnline: state.isOnline,
          isFlushing: false,
        );
      }
      _sawAuthSession = true;
      _lastAccessToken = nextSession.accessToken;
      _lastOfflinePreview = nextSession.isOfflinePreview;
    });

    ref.onDispose(() {
      _disposed = true;
      sub.cancel();
    });

    return OfflineSyncState(pendingQueue: queue, isOnline: true);
  }

  bool get _isLiveBackend {
    final session = ref.read(authControllerProvider).valueOrNull;
    return session != null && !session.isOfflinePreview;
  }

  Future<void> enqueue(PendingOfflineMutation item) async {
    final updated = [...state.pendingQueue, item];
    state = state.copyWith(pendingQueue: updated);
    await ref.read(familyRepositoryProvider).savePendingQueue(updated);
  }

  /// Kirim ulang antrean offline saat jaringan kembali (PRD FR-05.5 & FR-05.8).
  Future<({int flushedCount, Set<String> flushedIds})> flushQueue() async {
    if (state.pendingQueue.isEmpty || !state.isOnline || state.isFlushing) {
      return (flushedCount: 0, flushedIds: <String>{});
    }

    final epoch = _authEpoch;
    state = state.copyWith(isFlushing: true);
    final repo = ref.read(familyRepositoryProvider);
    final batch = List<PendingOfflineMutation>.from(state.pendingQueue);
    final flushedIds = <String>{};
    var flushedCount = 0;

    for (final item in batch) {
      if (_disposed || epoch != _authEpoch) {
        return (flushedCount: 0, flushedIds: <String>{});
      }
      if (!_isLiveBackend) {
        flushedCount++;
        flushedIds.add(item.clientEventId);
        continue;
      }
      final res = await repo.flushMutation(item);
      if (_disposed || epoch != _authEpoch) {
        return (flushedCount: 0, flushedIds: <String>{});
      }
      res.fold(
        (_) {},
        (_) {
          flushedCount++;
          flushedIds.add(item.clientEventId);
        },
      );
    }

    final updatedQueue = state.pendingQueue
        .where((item) => !flushedIds.contains(item.clientEventId))
        .toList();

    state = state.copyWith(
      pendingQueue: updatedQueue,
      isFlushing: false,
    );
    await repo.savePendingQueue(updatedQueue);
    return (flushedCount: flushedCount, flushedIds: flushedIds);
  }
}

final offlineSyncControllerProvider =
    NotifierProvider<OfflineSyncController, OfflineSyncState>(
  OfflineSyncController.new,
);
