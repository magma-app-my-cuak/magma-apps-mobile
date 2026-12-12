import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../geohazard/domain/repositories/geohazard_repository.dart';
import '../../domain/entities/important_place.dart';
import '../../domain/repositories/places_repository.dart';
import '../datasources/places_local_datasource.dart';
import '../datasources/places_remote_datasource.dart';

class PlacesRepositoryImpl implements PlacesRepository {
  PlacesRepositoryImpl({
    required PlacesLocalDatasource localDatasource,
    required GeohazardRepository geohazardRepository,
    PlacesRemoteDatasource? remoteDatasource,
    Uuid? uuid,
  })  : _local = localDatasource,
        _geohazard = geohazardRepository,
        _remote = remoteDatasource,
        _uuid = uuid ?? const Uuid();

  final PlacesLocalDatasource _local;
  final GeohazardRepository _geohazard;
  final PlacesRemoteDatasource? _remote;
  final Uuid _uuid;

  @override
  List<ImportantPlace> loadPlaces({bool isDemoPreview = false}) =>
      _local.loadPlaces(isDemoPreview: isDemoPreview);

  @override
  Future<void> savePlaces(List<ImportantPlace> places) =>
      _local.savePlaces(places);

  @override
  Future<Either<Failure, List<ImportantPlace>>> fetchRemotePlaces(
    String familyId,
  ) async {
    final remote = _remote;
    if (remote == null) {
      return const Left(ServerFailure('Layanan sinkronisasi lokasi belum siap.'));
    }
    try {
      return Right(await remote.listPlaces(familyId));
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, ImportantPlace>> createRemotePlace({
    required String familyId,
    required String name,
    required PlaceCategory category,
    String? address,
    required double lat,
    required double lng,
    double radiusM = 100.0,
  }) async {
    final remote = _remote;
    if (remote == null) {
      return const Left(ServerFailure('Layanan sinkronisasi lokasi belum siap.'));
    }
    try {
      return Right(
        await remote.createPlace(
          familyId: familyId,
          name: name,
          category: category,
          address: address,
          lat: lat,
          lng: lng,
          radiusM: radiusM,
        ),
      );
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<Either<Failure, void>> deleteRemotePlace({
    required String familyId,
    required String placeId,
  }) async {
    final remote = _remote;
    if (remote == null) {
      return const Left(ServerFailure('Layanan sinkronisasi lokasi belum siap.'));
    }
    try {
      await remote.deletePlace(familyId: familyId, placeId: placeId);
      return const Right(null);
    } catch (e) {
      return Left(mapExceptionToFailure(e));
    }
  }

  @override
  Future<ImportantPlace> addAndValidatePlace({
    required PlaceCategory category,
    required String label,
    required String address,
    required double lat,
    required double lng,
    required bool isAssemblyPoint,
    required List<ImportantPlace> currentPlaces,
    double radiusM = 100.0,
  }) async {
    final geoRes = await _geohazard.checkLocation(
      lat: lat,
      lng: lng,
      forceRefresh: true,
    );

    final assessment = geoRes.fold((_) => null, (data) => data);
    final status = assessment == null
        ? PlaceValidationStatus.unchecked
        : (assessment.isSafeForAssemblyPoint
            ? PlaceValidationStatus.verifiedSafe
            : PlaceValidationStatus.inHazardZone);

    return ImportantPlace(
      id: _uuid.v4(),
      category: category,
      label: label.trim(),
      address: address.trim().isNotEmpty
          ? address.trim()
          : (assessment?.areaLabel ??
              '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
      lat: lat,
      lng: lng,
      isAssemblyPoint: isAssemblyPoint,
      radiusM: radiusM,
      validationStatus: status,
      geohazard: assessment,
    );
  }

  @override
  Future<ImportantPlace?> revalidatePlace(ImportantPlace target) async {
    final geoRes = await _geohazard.checkLocation(
      lat: target.lat,
      lng: target.lng,
      forceRefresh: true,
    );
    final assessment = geoRes.fold((_) => null, (data) => data);
    if (assessment == null) return null;

    return target.copyWith(
      geohazard: assessment,
      validationStatus: assessment.isSafeForAssemblyPoint
          ? PlaceValidationStatus.verifiedSafe
          : PlaceValidationStatus.inHazardZone,
    );
  }
}
