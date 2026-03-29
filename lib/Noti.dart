import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';

class Noti {
  static final FlutterTts _flutterTts = FlutterTts();

  /// Initialize local notifications + TTS
  static Future initialize(
      FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin) async {
    const androidInitialize = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initializationSettings = InitializationSettings(android: androidInitialize);

    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // 🔹 TTS settings
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5); // Speed of speech
    await _flutterTts.setVolume(1.0);     // Volume
    await _flutterTts.setPitch(1.0);      // Tone
  }

  /// Show notification + Voice
  static Future showBigTextNotification({
    var id = 0,
    required String title,
    required String body,
    var payload,
    required FlutterLocalNotificationsPlugin fln,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'channelId',
      'channelName',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    // 🔹 Show local notification
    await fln.show(id, title, body, notificationDetails);

    // 🔹 Speak using TTS
    await _flutterTts.speak("$title. $body");
  }
}
