import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings();
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    
    await _notifications.initialize(settings);
  }
  // General show method for any alert type
  static Future<void> show({
    required String title,
    required String body,
    int? importance,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'alerts_channel',
      'Alerts',
      importance: importance == 2 ? Importance.high : Importance.defaultImportance,
      priority: importance == 2 ? Priority.high : Priority.defaultPriority,
      enableVibration: importance == 2,
    );
    const iosDetails = DarwinNotificationDetails();
    final details = NotificationDetails(android: androidDetails, iOS: iosDetails);
    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      title,
      body,
      details,
    );
  }

  static Future<void> showHighRiskAlert(String message) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'high_risk_channel',
      'High Risk Alerts',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
    );
    
    const NotificationDetails details = NotificationDetails(android: androidDetails);
    
    await _notifications.show(
      DateTime.now().millisecond,
      '⚠️ High Risk Alert',
      message,
      details,
    );
  }
}