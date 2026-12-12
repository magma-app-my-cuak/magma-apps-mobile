import '../entities/hazard_entities.dart';

abstract class HazardRepository {
  Future<HazardSnapshot> fetchHazards({required bool useLiveBackend});
}
