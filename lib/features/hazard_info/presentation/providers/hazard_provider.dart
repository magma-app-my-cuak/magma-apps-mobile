import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/hazard_info_repository.dart';

class HazardController extends AsyncNotifier<HazardSnapshot> {
  @override
  Future<HazardSnapshot> build() async {
    final session = ref.watch(authControllerProvider).valueOrNull;
    final useLiveBackend = session != null && !session.isOfflinePreview;
    return ref
        .read(hazardInfoRepositoryProvider)
        .fetchHazards(useLiveBackend: useLiveBackend);
  }

  Future<void> refresh() async {
    final session = ref.read(authControllerProvider).valueOrNull;
    final useLiveBackend = session != null && !session.isOfflinePreview;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref
          .read(hazardInfoRepositoryProvider)
          .fetchHazards(useLiveBackend: useLiveBackend),
    );
  }
}

final hazardControllerProvider =
    AsyncNotifierProvider<HazardController, HazardSnapshot>(
  HazardController.new,
);
