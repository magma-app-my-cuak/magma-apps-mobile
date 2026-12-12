class DeviceLocationSnapshot {
  const DeviceLocationSnapshot({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.recordedAt,
    this.batteryPct,
  });

  final double lat;
  final double lng;
  final double accuracyM;
  final DateTime recordedAt;
  final int? batteryPct;
}

enum LocationPermissionState {
  granted,
  denied,
  deniedForever,
}

abstract class LocationGateway {
  Future<LocationPermissionState> requestPermission();
  Future<DeviceLocationSnapshot?> captureCurrentLocation();
}
