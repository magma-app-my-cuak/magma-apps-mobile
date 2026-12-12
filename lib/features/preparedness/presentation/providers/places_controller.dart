import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/di/repository_providers.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../family_map/presentation/providers/family_workspace_controller.dart';
import '../../domain/entities/important_place.dart';

class PlacesState {
  const PlacesState({
    required this.places,
    this.isLoading = false,
    this.error,
    this.lastUpdatedAt,
  });

  final List<ImportantPlace> places;
  final bool isLoading;
  final String? error;
  final DateTime? lastUpdatedAt;

  bool get isEmpty => !isLoading && places.isEmpty;

  bool get isStale =>
      lastUpdatedAt != null &&
      DateTime.now().difference(lastUpdatedAt!) > const Duration(minutes: 30);

  ImportantPlace? get primaryAssemblyPoint {
    for (final p in places) {
      if (p.isAssemblyPoint) return p;
    }
    return null;
  }

  PlacesState copyWith({
    List<ImportantPlace>? places,
    bool? isLoading,
    String? error,
    bool clearError = false,
    DateTime? lastUpdatedAt,
  }) {
    return PlacesState(
      places: places ?? this.places,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }
}

class PlacesController extends Notifier<PlacesState> {
  int _authEpoch = 0;
  int _groupEpoch = 0;
  bool _disposed = false;
  bool _sawAuthSession = false;
  bool _loggedOutOnce = false;
  String? _lastAccessToken;
  bool? _lastOfflinePreview;

  @override
  PlacesState build() {
    _disposed = false;
    final repo = ref.read(placesRepositoryProvider);
    final initialAuth = ref.read(authControllerProvider).valueOrNull;
    var places = initialAuth != null && initialAuth.isOfflinePreview
        ? repo.loadPlaces(isDemoPreview: true)
        : repo.loadPlaces();

    _sawAuthSession = initialAuth != null;
    _loggedOutOnce = false;
    _lastAccessToken = initialAuth?.accessToken;
    _lastOfflinePreview = initialAuth?.isOfflinePreview;

    ref.listen<AsyncValue<AuthSession?>>(authControllerProvider, (prev, next) {
      if (next is! AsyncData<AuthSession?>) return;
      final nextSession = next.valueOrNull;
      if (nextSession == null) {
        if (_sawAuthSession || prev?.valueOrNull != null) {
          _authEpoch++;
          _groupEpoch++;
          _sawAuthSession = false;
          _loggedOutOnce = true;
          _lastAccessToken = null;
          _lastOfflinePreview = null;
          state = PlacesState(places: repo.loadPlaces());
        }
        return;
      }

      final sessionChanged = _loggedOutOnce ||
          !_sawAuthSession ||
          _lastAccessToken != nextSession.accessToken ||
          _lastOfflinePreview != nextSession.isOfflinePreview;

      if (sessionChanged) {
        _authEpoch++;
        _groupEpoch++;
        _loggedOutOnce = false;
        final loaded = nextSession.isOfflinePreview
            ? repo.loadPlaces(isDemoPreview: true)
            : repo.loadPlaces();
        state = PlacesState(places: loaded);
      }
      _sawAuthSession = true;
      _lastAccessToken = nextSession.accessToken;
      _lastOfflinePreview = nextSession.isOfflinePreview;

      if (sessionChanged && !nextSession.isOfflinePreview) {
        final ws = ref.read(familyWorkspaceControllerProvider);
        if (ws.activeGroupId.isNotEmpty) {
          unawaited(refreshPlaces(familyIdOverride: ws.activeGroupId));
        } else if (ws.hasSyncedBackend &&
            !ws.isLoading &&
            !ws.isSyncing &&
            ws.groups.isEmpty &&
            ws.error == null &&
            state.places.isNotEmpty) {
          state = state.copyWith(
            places: const [],
            isLoading: false,
            clearError: true,
            lastUpdatedAt: DateTime.now(),
          );
          unawaited(repo.savePlaces(const []));
        }
      }
    });

    ref.listen<
        ({
          String activeGroupId,
          bool isLoading,
          bool isSyncing,
          bool isEmptyGroups,
          bool hasSyncedBackend,
          String? error,
        })>(
      familyWorkspaceControllerProvider.select(
        (s) => (
          activeGroupId: s.activeGroupId,
          isLoading: s.isLoading,
          isSyncing: s.isSyncing,
          isEmptyGroups: s.groups.isEmpty,
          hasSyncedBackend: s.hasSyncedBackend,
          error: s.error,
        ),
      ),
      (prev, next) {
        final groupChanged = prev?.activeGroupId != next.activeGroupId;
        if (groupChanged) {
          _groupEpoch++;
        }
        if (next.activeGroupId.isEmpty) {
          final settledEmpty = !next.isLoading &&
              !next.isSyncing &&
              next.hasSyncedBackend &&
              next.isEmptyGroups &&
              next.error == null;
          final hadGroupBefore =
              prev != null && prev.activeGroupId.isNotEmpty;
          if (_isLiveBackend && (hadGroupBefore || settledEmpty)) {
            final hadPlaces = state.places.isNotEmpty;
            if (hadPlaces ||
                hadGroupBefore ||
                state.isLoading ||
                state.error != null) {
              state = state.copyWith(
                places: const [],
                isLoading: false,
                clearError: true,
                lastUpdatedAt: DateTime.now(),
              );
            }
            if (hadPlaces || hadGroupBefore) {
              unawaited(repo.savePlaces(const []));
            }
          }
          return;
        }
        if (!groupChanged) return;
        if (_isLiveBackend) {
          unawaited(refreshPlaces(familyIdOverride: next.activeGroupId));
        }
      },
    );

    if (initialAuth != null && !initialAuth.isOfflinePreview) {
      final ws = ref.read(familyWorkspaceControllerProvider);
      final activeGroupId = ws.activeGroupId;
      if (activeGroupId.isNotEmpty) {
        Future.microtask(() {
          if (!_disposed) {
            refreshPlaces(familyIdOverride: activeGroupId);
          }
        });
      } else if (ws.hasSyncedBackend &&
          !ws.isLoading &&
          !ws.isSyncing &&
          ws.groups.isEmpty &&
          ws.error == null &&
          places.isNotEmpty) {
        places = const [];
        unawaited(repo.savePlaces(const []));
      }
    }

    ref.onDispose(() {
      _disposed = true;
    });

    return PlacesState(places: places, lastUpdatedAt: DateTime.now());
  }

  bool get _isLiveBackend {
    final session = ref.read(authControllerProvider).valueOrNull;
    return session != null && !session.isOfflinePreview;
  }

  String get _activeFamilyId {
    return ref.read(familyWorkspaceControllerProvider).activeGroupId;
  }

  Future<void> refreshPlaces({String? familyIdOverride}) async {
    final authEpoch = _authEpoch;
    final groupEpoch = _groupEpoch;
    final familyId = familyIdOverride ?? _activeFamilyId;
    if (!_isLiveBackend || familyId.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        clearError: true,
        lastUpdatedAt: DateTime.now(),
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(placesRepositoryProvider);
    final res = await repo.fetchRemotePlaces(familyId);
    if (_disposed ||
        authEpoch != _authEpoch ||
        groupEpoch != _groupEpoch ||
        familyId != _activeFamilyId) {
      return;
    }

    await res.fold(
      (failure) async {
        state = state.copyWith(
          isLoading: false,
          error: failure.message,
        );
      },
      (remotePlaces) async {
        final prevByCoords = {
          for (final p in state.places)
            '${p.lat.toStringAsFixed(5)}:${p.lng.toStringAsFixed(5)}': p,
        };
        final merged = remotePlaces.map((remotePlace) {
          final key =
              '${remotePlace.lat.toStringAsFixed(5)}:${remotePlace.lng.toStringAsFixed(5)}';
          final prev = prevByCoords[key];
          if (prev?.geohazard != null) {
            return remotePlace.copyWith(
              geohazard: prev!.geohazard,
              validationStatus: prev.validationStatus,
            );
          }
          return remotePlace;
        }).toList();

        state = state.copyWith(
          places: merged,
          isLoading: false,
          clearError: true,
          lastUpdatedAt: DateTime.now(),
        );
        await repo.savePlaces(merged);
      },
    );
  }

  /// Tambah / validasi Lokasi Penting & Titik Kumpul via REAL MAGMA `/public/geohazard/my-location` (PRD F-06) + sync ke BE saat live.
  Future<ImportantPlace> addAndValidatePlace({
    required PlaceCategory category,
    required String label,
    required String address,
    required double lat,
    required double lng,
    required bool isAssemblyPoint,
    double radiusM = 100.0,
  }) async {
    final authEpoch = _authEpoch;
    final groupEpoch = _groupEpoch;
    final familyId = _activeFamilyId;
    final repo = ref.read(placesRepositoryProvider);
    final validatedPlace = await repo.addAndValidatePlace(
      category: category,
      label: label,
      address: address,
      lat: lat,
      lng: lng,
      isAssemblyPoint: isAssemblyPoint,
      currentPlaces: state.places,
    );
    if (_disposed ||
        authEpoch != _authEpoch ||
        groupEpoch != _groupEpoch ||
        familyId != _activeFamilyId) {
      return validatedPlace;
    }

    var finalPlace = validatedPlace.copyWith(radiusM: radiusM);
    String? syncError;
    if (_isLiveBackend && familyId.isNotEmpty) {
      final remoteRes = await repo.createRemotePlace(
        familyId: familyId,
        name: finalPlace.label,
        category: finalPlace.category,
        address: finalPlace.address,
        lat: finalPlace.lat,
        lng: finalPlace.lng,
        radiusM: radiusM,
      );
      if (_disposed ||
          authEpoch != _authEpoch ||
          groupEpoch != _groupEpoch ||
          familyId != _activeFamilyId) {
        return finalPlace;
      }
      remoteRes.fold(
        (failure) {
          syncError = failure.message;
        },
        (serverPlace) {
          finalPlace = serverPlace.copyWith(
            isAssemblyPoint:
                isAssemblyPoint || serverPlace.isAssemblyPoint,
            validationStatus: finalPlace.validationStatus,
            geohazard: finalPlace.geohazard,
          );
        },
      );
    }

    final updatedPlaces = [
      finalPlace,
      ...state.places.map(
        (p) => isAssemblyPoint && p.isAssemblyPoint
            ? p.copyWith(isAssemblyPoint: false)
            : p,
      ),
    ];
    state = state.copyWith(
      places: updatedPlaces,
      error: syncError,
      clearError: syncError == null,
      lastUpdatedAt: DateTime.now(),
    );
    await repo.savePlaces(updatedPlaces);
    return finalPlace;
  }

  Future<String?> deletePlace(String placeId) async {
    final authEpoch = _authEpoch;
    final groupEpoch = _groupEpoch;
    final repo = ref.read(placesRepositoryProvider);
    final familyId = _activeFamilyId;
    if (_isLiveBackend && familyId.isNotEmpty) {
      final res = await repo.deleteRemotePlace(
        familyId: familyId,
        placeId: placeId,
      );
      if (_disposed || authEpoch != _authEpoch) {
        return 'Sesi berubah sebelum lokasi dihapus.';
      }
      if (groupEpoch != _groupEpoch || familyId != _activeFamilyId) {
        return 'Grup aktif berubah sebelum lokasi dihapus.';
      }
      final failureMsg = res.fold((f) => f.message, (_) => null);
      if (failureMsg != null) {
        state = state.copyWith(error: failureMsg);
        return failureMsg;
      }
    }

    final remaining = state.places.where((p) => p.id != placeId).toList();
    state = state.copyWith(
      places: remaining,
      clearError: true,
      lastUpdatedAt: DateTime.now(),
    );
    await repo.savePlaces(remaining);
    return null;
  }

  Future<void> revalidatePlace(String placeId) async {
    final authEpoch = _authEpoch;
    final groupEpoch = _groupEpoch;
    final familyId = _activeFamilyId;
    final matches = state.places.where((p) => p.id == placeId);
    if (matches.isEmpty) return;
    final target = matches.first;
    final repo = ref.read(placesRepositoryProvider);
    final updatedPlace = await repo.revalidatePlace(target);
    if (updatedPlace == null ||
        _disposed ||
        authEpoch != _authEpoch ||
        groupEpoch != _groupEpoch ||
        familyId != _activeFamilyId) {
      return;
    }

    final updated = state.places
        .map((p) => p.id == placeId ? updatedPlace : p)
        .toList();
    state = state.copyWith(
      places: updated,
      lastUpdatedAt: DateTime.now(),
    );
    await repo.savePlaces(updated);
  }
}

final placesControllerProvider =
    NotifierProvider<PlacesController, PlacesState>(PlacesController.new);
