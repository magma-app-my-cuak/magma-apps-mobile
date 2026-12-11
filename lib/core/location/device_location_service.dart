import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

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

class DeviceLocationService {
  DeviceLocationService({Battery? battery}) : _battery = battery ?? Battery();
  final Battery _battery;

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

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

final deviceLocationServiceProvider = Provider<DeviceLocationService>(
  (ref) => DeviceLocationService(),
);
