class AppConstants {
  static const String appName = 'Traffic Safety AI';
  static const String apiBaseUrl = 'https://accident-system-c1571-default-rtdb.firebaseio.com/';
  
  // Risk thresholds
  static const double lowRiskThreshold = 0.3;
  static const double mediumRiskThreshold = 0.6;
  static const double highRiskThreshold = 0.8;
  
  // Sensor update intervals (in milliseconds)
  static const int sensorUpdateInterval = 5000;
  static const int locationUpdateInterval = 10000;
  
  // Emergency contacts
  static const String emergencyNumber = '911';
  static const String policeNumber = '911';
  static const String ambulanceNumber = '911';
}