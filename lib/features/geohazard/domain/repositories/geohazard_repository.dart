import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failures.dart';
import '../entities/geohazard_assessment.dart';

abstract class GeohazardRepository {
  /// Cek 5 kawasan bahaya geologi via GET /public/geohazard/my-location?lat=&lng=
  /// dengan cache 6 jam berbasis pembulatan 3 desimal (PRD FR-03.3).
  Future<Either<Failure, GeohazardAssessment>> checkLocation({
    required double lat,
    required double lng,
    bool forceRefresh = false,
  });
}
