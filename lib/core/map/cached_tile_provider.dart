import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_map/flutter_map.dart';

/// CacheManager khusus tile peta CARTO & WMS PVMBG agar tile tersimpan di disk
/// hingga 7 hari (maks 800 tile) sehingga peta ringan dan tidak terus mengunduh ulang.
class CuakMapTileCacheManager {
  CuakMapTileCacheManager._();

  static const String cacheKey = 'cuak_map_tiles_v1';

  static final CacheManager instance = CacheManager(
    Config(
      cacheKey,
      stalePeriod: const Duration(days: 7),
      maxNrOfCacheObjects: 800,
    ),
  );
}

/// TileProvider `flutter_map` berbasis disk cache (`cached_network_image`).
/// Saat berjalan di lingkungan widget test headless (`TestWidgetsFlutterBinding`),
/// otomatis fallback ke `NetworkTileProvider` agar tidak memanggil sqflite/path_provider.
class CuakCachedTileProvider extends TileProvider {
  CuakCachedTileProvider({
    super.headers,
    CacheManager? cacheManager,
  }) : _cacheManager = cacheManager ?? CuakMapTileCacheManager.instance;

  final CacheManager _cacheManager;

  static TileProvider create({Map<String, String>? headers}) {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    if (bindingName.contains('Test')) {
      return NetworkTileProvider(headers: headers);
    }
    return CuakCachedTileProvider(headers: headers);
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return CachedNetworkImageProvider(
      getTileUrl(coordinates, options),
      headers: headers,
      cacheManager: _cacheManager,
    );
  }
}
