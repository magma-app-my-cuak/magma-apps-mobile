import 'package:dio/dio.dart';
import '../../../../core/error/dio_error_mapper.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../domain/entities/important_place.dart';

class PlacesRemoteDatasource {
  PlacesRemoteDatasource(this._dio);
  final Dio _dio;

  Future<List<ImportantPlace>> listPlaces(String familyId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.familyPlaces(familyId),
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      final list = payload['places'] as List<dynamic>? ?? [];
      return list.map((raw) {
        return _fromApiMap(Map<String, dynamic>.from(raw as Map));
      }).toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<ImportantPlace> createPlace({
    required String familyId,
    required String name,
    required PlaceCategory category,
    String? address,
    required double lat,
    required double lng,
    double radiusM = 100.0,
  }) async {
    try {
      final trimmedAddress = address?.trim() ?? '';
      final res = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.familyPlaces(familyId),
        data: {
          'name': name.trim(),
          'category': category.apiValue,
          'address': trimmedAddress.isEmpty ? null : trimmedAddress,
          'lat': lat,
          'lng': lng,
          'radius_m': radiusM,
        },
      );
      final payload = res.data?['payload'] as Map<String, dynamic>? ?? {};
      return _fromApiMap(payload);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<void> deletePlace({
    required String familyId,
    required String placeId,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        ApiEndpoints.familyPlace(familyId, placeId),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  ImportantPlace _fromApiMap(Map<String, dynamic> m) {
    final category = PlaceCategory.fromApi(m['category']?.toString());
    return ImportantPlace(
      id: m['id']?.toString() ?? '',
      familyId: m['family_id']?.toString(),
      category: category,
      label: m['name']?.toString() ?? '',
      address: m['address']?.toString() ?? '',
      lat: (m['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (m['lng'] as num?)?.toDouble() ?? 0.0,
      isAssemblyPoint: category == PlaceCategory.assemblyPoint,
      radiusM: (m['radius_m'] as num?)?.toDouble() ?? 100.0,
      createdBy: m['created_by']?.toString(),
      createdAt: m['created_at'] != null
          ? DateTime.tryParse(m['created_at'].toString())
          : null,
    );
  }
}
