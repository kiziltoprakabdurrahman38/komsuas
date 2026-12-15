import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static int _seq = 1000;
  static void Function(String? payload)? onSelect;
  static String? launchPayload;

  static Future<void> init() async {
    if (_ready) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        onSelect?.call(response.payload);
      },
    );
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp == true) {
      launchPayload = details!.notificationResponse?.payload;
    }
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        'komsuas_orders',
        'Sipariş bildirimleri',
        description: 'Yeni sipariş, teslime hazır ve iptal bildirimleri',
        importance: Importance.high,
      ),
    );
    _ready = true;
  }

  static Future<void> show({
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      if (!_ready) await init();
      await _plugin.show(
        _seq++,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'komsuas_orders',
            'Sipariş bildirimleri',
            channelDescription: 'Yeni sipariş, teslime hazır ve iptal bildirimleri',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (_) {
      // Offline / permission denied — in-app banner still works.
    }
  }
}
