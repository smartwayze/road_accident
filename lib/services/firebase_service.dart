import 'package:firebase_database/firebase_database.dart';

class FirebaseService {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  Map<String, dynamic> sensorData = {};

  Future<void> fetchSensorData() async {
    try {
      final snapshot = await _database.child('Sensors').get();
      if (snapshot.exists) {
        sensorData = Map<String, dynamic>.from(snapshot.value as Map);
        print('Sensor data loaded: $sensorData');
      } else {
        print('No sensor data found, using fallback data');
        _useFallbackData();
      }
    } catch (e) {
      print('Error fetching sensor data: $e');
      _useFallbackData();
    }
  }

  void _useFallbackData() {
    sensorData = {
      'air_quality': 'Good',
      'air_raw': 0,
      'altitude': 572.1,
      'distance': 122,
      'gps_valid': false,
      'is_raining': false,
      'polluted': true,
      'pressure': 946.4,
      'rain': 'No Rain',
      'rain_raw': 4095,
      'temperature': 26.7,
    };
  }

  Stream<DatabaseEvent> listenToSensorData() {
    return _database.child('Sensors').onValue;
  }

  Future<void> savePredictionHistory(Map<String, dynamic> prediction) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await _database.child('predictions/$timestamp').set(prediction);
      print('Prediction saved successfully');
    } catch (e) {
      print('Error saving prediction: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPredictionHistory() async {
    try {
      final snapshot = await _database.child('predictions').get();
      if (snapshot.exists) {
        final Map<dynamic, dynamic> data = snapshot.value as Map;
        return data.entries.map((entry) => Map<String, dynamic>.from(entry.value)).toList();
      }
    } catch (e) {
      print('Error fetching history: $e');
    }
    return [];
  }

  Future<void> sendEmergencyAlert(Map<String, dynamic> accidentData) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await _database.child('emergency_alerts/$timestamp').set({
        ...accidentData,
        'timestamp': timestamp,
        'status': 'pending',
      });
      print('Emergency alert sent');
    } catch (e) {
      print('Error sending emergency alert: $e');
    }
  }
}