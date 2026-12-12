import '../../../../core/storage/local_cache_service.dart';
import '../../../family_map/data/demo_family_seed.dart';
import '../../domain/entities/important_place.dart';

class PlacesLocalDatasource {
  PlacesLocalDatasource(this._cache);

  final LocalCacheService _cache;
  static const _kPlacesKey = 'cuak_important_places';

  List<ImportantPlace> loadPlaces({bool isDemoPreview = false}) {
    final savedPlacesRaw = _cache.readJson(_kPlacesKey);
    if (savedPlacesRaw is List) {
      final parsed = <ImportantPlace>[];
      for (final raw in savedPlacesRaw) {
        if (raw is! Map) continue;
        try {
          final map = Map<String, dynamic>.from(raw);
          final latOk = map['lat'] is num ||
              (map['lat'] is String &&
                  double.tryParse(map['lat'] as String) != null);
          final lngOk = map['lng'] is num ||
              (map['lng'] is String &&
                  double.tryParse(map['lng'] as String) != null);
          if (!latOk || !lngOk) continue;
          parsed.add(ImportantPlace.fromJson(map));
        } catch (_) {
          // Lewati elemen cache yang korup.
        }
      }
      return parsed;
    }
    return isDemoPreview
        ? DemoFamilySeed.initialPlaces(DateTime.now())
        : <ImportantPlace>[];
  }

  Future<void> savePlaces(List<ImportantPlace> places) async {
    await _cache.writeJson(
      _kPlacesKey,
      places.map((e) => e.toJson()).toList(),
    );
  }
}
