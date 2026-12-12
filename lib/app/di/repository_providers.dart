import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/location/device_location_service.dart';
import '../../core/network/connectivity_plus_gateway.dart';
import '../../core/network/dio_provider.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/storage/local_cache_service.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../features/auth/data/datasources/firebase_auth_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/family_map/data/datasources/backend_family_datasource.dart';
import '../../features/family_map/data/datasources/family_local_datasource.dart';
import '../../features/family_map/data/repositories/family_repository_impl.dart';
import '../../features/family_map/domain/repositories/family_repository.dart';
import '../../features/geohazard/data/repositories/geohazard_repository_impl.dart';
import '../../features/geohazard/domain/repositories/geohazard_repository.dart';
import '../../features/hazard_info/data/repositories/hazard_info_repository.dart';
import '../../features/hazard_info/domain/repositories/hazard_repository.dart';
import '../../features/offline_guide/data/offline_safety_guides.dart';
import '../../features/offline_guide/domain/repositories/offline_guide_repository.dart';
import '../../features/preparedness/data/datasources/places_local_datasource.dart';
import '../../features/preparedness/data/datasources/places_remote_datasource.dart';
import '../../features/preparedness/data/repositories/places_repository_impl.dart';
import '../../features/preparedness/domain/repositories/places_repository.dart';

final firebaseReadyProvider = Provider<bool>((ref) => FirebaseBootstrap.isReady);

final locationGatewayProvider = Provider<LocationGateway>(
  (ref) => DeviceLocationService(),
);

final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => NotificationService.instance,
);

final connectivityGatewayProvider = Provider<ConnectivityGateway>(
  (ref) => ConnectivityPlusGateway(),
);

final firebaseAuthDataSourceProvider = Provider<FirebaseAuthDataSource>(
  (ref) => FirebaseAuthDataSource(),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    backendDio: ref.watch(backendDioProvider),
    secureStorage: ref.watch(secureStorageProvider),
    localCache: ref.watch(localCacheProvider),
    firebaseAuthDataSource: ref.watch(firebaseAuthDataSourceProvider),
    notificationGateway: ref.watch(notificationGatewayProvider),
  );
});

final geohazardRepositoryProvider = Provider<GeohazardRepository>((ref) {
  return GeohazardRepositoryImpl(
    magmaPublicDio: ref.watch(magmaPublicDioProvider),
    localCache: ref.watch(localCacheProvider),
  );
});

final hazardRepositoryProvider = Provider<HazardRepository>((ref) {
  return HazardInfoRepository(
    backendDio: ref.watch(backendDioProvider),
    proxyDio: ref.watch(magmaProxyDioProvider),
  );
});

final familyLocalDatasourceProvider = Provider<FamilyLocalDatasource>((ref) {
  return FamilyLocalDatasource(ref.watch(localCacheProvider));
});

final backendFamilyDatasourceProvider = Provider<BackendFamilyDatasource>((ref) {
  return BackendFamilyDatasource(ref.watch(backendDioProvider));
});

final familyRepositoryProvider = Provider<FamilyRepository>((ref) {
  return FamilyRepositoryImpl(
    remoteDatasource: ref.watch(backendFamilyDatasourceProvider),
    localDatasource: ref.watch(familyLocalDatasourceProvider),
  );
});

final placesLocalDatasourceProvider = Provider<PlacesLocalDatasource>((ref) {
  return PlacesLocalDatasource(ref.watch(localCacheProvider));
});

final placesRemoteDatasourceProvider = Provider<PlacesRemoteDatasource>((ref) {
  return PlacesRemoteDatasource(ref.watch(backendDioProvider));
});

final placesRepositoryProvider = Provider<PlacesRepository>((ref) {
  return PlacesRepositoryImpl(
    localDatasource: ref.watch(placesLocalDatasourceProvider),
    geohazardRepository: ref.watch(geohazardRepositoryProvider),
    remoteDatasource: ref.watch(placesRemoteDatasourceProvider),
  );
});

final offlineGuideRepositoryProvider = Provider<OfflineGuideRepository>((ref) {
  return const OfflineGuideRepositoryImpl();
});
