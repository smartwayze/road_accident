import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_database/firebase_database.dart';

class LocationService {
  static Future<Position?> getCurrentLocation() async {
    // ✅ FIXED: correct path is Sensors/current not Sensors
    final ref = FirebaseDatabase.instance.ref('Sensors/current');
    final snapshot = await ref.get();

    if (snapshot.exists) {
      final data = snapshot.value as Map<dynamic, dynamic>;
      final bool gpsValid = data['gps_valid'] == true;

      if (gpsValid) {
        final double lat      = (data['latitude']  ?? 0).toDouble();
        final double lon      = (data['longitude'] ?? 0).toDouble();
        final double altitude = (data['altitude']  ?? 0).toDouble();

        print('Using Sensor GPS: lat=$lat, lon=$lon');
        return Position(
          latitude        : lat,
          longitude       : lon,
          timestamp       : DateTime.now(),
          accuracy        : 0,
          altitude        : altitude,
          altitudeAccuracy: 0,
          heading         : 0,
          headingAccuracy : 0,
          speed           : 0,
          speedAccuracy   : 0,
        );
      }
    }

    // gps_valid false — fall back to device GPS
    print('Firebase GPS not valid, using device GPS...');
    return await _getDeviceLocation();
  }

  static Future<Position?> _getDeviceLocation() async {
    // ✅ FIXED: Check if location service is ON first
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print('Location services are disabled.');
      await Geolocator.openLocationSettings(); // asks user to turn on GPS
      return null;
    }

    // ✅ FIXED: Use Geolocator directly instead of permission_handler
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission(); // shows popup
    }

    if (permission == LocationPermission.deniedForever) {
      print('Location permission permanently denied.');
      await Geolocator.openAppSettings(); // opens phone settings
      return null;
    }

    if (permission == LocationPermission.denied) {
      print('Location permission denied.');
      return null;
    }

    // ✅ Permission granted — get position
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      print('Device GPS: lat=${pos.latitude}, lon=${pos.longitude}');
      return pos;
    } catch (e) {
      print('Device GPS error: $e');
      return null;
    }
  }

  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  static Future<double> calculateDistance(
      double lat1, double lon1,
      double lat2, double lon2,
      ) async {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }
}