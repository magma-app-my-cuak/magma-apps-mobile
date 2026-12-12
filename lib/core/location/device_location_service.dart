import 'package:battery_plus/battery_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'location_gateway.dart';

export 'location_gateway.dart';

class DeviceLocationService implements LocationGateway {
  DeviceLocationService({Battery? battery}) : _battery = battery ?? Battery();
  final Battery _battery;

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermissionState> requestPermission() async {
    final permission = await Geolocator.requestPermission();
    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse =>
        LocationPermissionState.granted,
      LocationPermission.deniedForever => LocationPermissionState.deniedForever,
      LocationPermission.denied ||
      LocationPermission.unableToDetermine =>
        LocationPermissionState.denied,
    };
  }

  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<int?> readBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return null;
    }
  }

  /// Mengambil posisi GPS perangkat saat ini beserta sisa baterai.
  @override
  Future<DeviceLocationSnapshot?> captureCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      final battery = await readBatteryLevel();
      return DeviceLocationSnapshot(
        lat: pos.latitude,
        lng: pos.longitude,
        accuracyM: pos.accuracy,
        recordedAt: DateTime.now().toUtc(),
        batteryPct: battery,
      );
    } catch (_) {
      return null;
    }
  }
}
