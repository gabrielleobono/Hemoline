import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Affichage des notifications quand l'app est au premier plan (bannière
/// native Android/iOS).
///
/// Deux sources : les messages push FCM reçus app ouverte
/// (cf. `PushNotificationsService`) et le watcher Firestore des alertes
/// compatibles. Une même alerte utilise toujours le même identifiant de
/// notification : si les deux sources la signalent, la seconde remplace la
/// première au lieu de créer un doublon.
abstract final class LocalNotificationsService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Canal aussi utilisé par les push FCM (cf. AndroidManifest :
  /// `default_notification_channel_id`) : priorité haute, son et bannière.
  static const channelId = 'blood_alerts';

  static const _channel = AndroidNotificationChannel(
    channelId,
    'Alertes sang compatibles',
    description:
        "Notifie quand une alerte sang correspond à votre groupe et que vous êtes disponible.",
    importance: Importance.high,
  );

  /// Appelé quand l'utilisateur touche une notification liée à une alerte.
  static void Function(String alertId)? onOpenAlert;

  static Future<void> initialize() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Les permissions sont demandées par PushNotificationsService, une fois
    // l'utilisateur connecté, et non au premier lancement.
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        final alertId = response.payload;
        if (alertId != null && alertId.isNotEmpty) onOpenAlert?.call(alertId);
      },
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
  }

  static Future<void> show({
    required String title,
    required String body,
    String? alertId,
  }) {
    final id = alertId != null
        ? alertId.hashCode & 0x7fffffff
        : DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: alertId,
    );
  }
}
