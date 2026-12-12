import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failures.dart';
import '../entities/important_place.dart';

abstract class PlacesRepository {
  List<ImportantPlace> loadPlaces({bool isDemoPreview = false});
  Future<void> savePlaces(List<ImportantPlace> places);
  Future<Either<Failure, List<ImportantPlace>>> fetchRemotePlaces(
    String familyId,
  );
  Future<Either<Failure, ImportantPlace>> createRemotePlace({
    required String familyId,
    required String name,
    required PlaceCategory category,
    String? address,
    required double lat,
    required double lng,
    double radiusM = 100.0,
  });
  Future<Either<Failure, void>> deleteRemotePlace({
    required String familyId,
    required String placeId,
  });
  Future<ImportantPlace> addAndValidatePlace({
    required PlaceCategory category,
    required String label,
    required String address,
    required double lat,
    required double lng,
    required bool isAssemblyPoint,
    required List<ImportantPlace> currentPlaces,
    double radiusM = 100.0,
  });
  Future<ImportantPlace?> revalidatePlace(ImportantPlace target);
}
