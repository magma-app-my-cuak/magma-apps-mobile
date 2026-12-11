import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/hazard_info_repository.dart';

class HazardController extends AsyncNotifier<HazardSnapshot> {
  @override
  Future<HazardSnapshot> build() async {
    return ref.read(hazardInfoRepositoryProvider).fetchHazards();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(hazardInfoRepositoryProvider).fetchHazards(),
    );
  }
}

final hazardControllerProvider =
    AsyncNotifierProvider<HazardController, HazardSnapshot>(
  HazardController.new,
);
