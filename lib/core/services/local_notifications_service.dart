import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../router/app_router.dart';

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

  /// Canal des messages échangés entre l'auteur d'une alerte et un donneur
  /// (même nom côté back-office : `AlertMessenger::CHAT_CHANNEL`).
  static const chatChannelId = 'chat_messages';

  static const _channel = AndroidNotificationChannel(
    channelId,
    'Alertes sang compatibles',
    description:
        "Notifie quand une alerte sang correspond à votre groupe et que vous êtes disponible.",
    importance: Importance.high,
  );

  static const _chatChannel = AndroidNotificationChannel(
    chatChannelId,
    'Messages',
    description:
        'Messages entre l’auteur d’une alerte et les donneurs en route.',
    importance: Importance.high,
  );

  /// Appelé quand l'utilisateur touche une notification : chemin de l'écran
  /// à ouvrir (alerte ou conversation).
  static void Function(String location)? onOpen;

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
        final location = response.payload;
        if (location == null || location.isEmpty) return;
        // Anciennes notifications : la charge utile était l'id de l'alerte.
        onOpen?.call(
          location.startsWith('/')
              ? location
              : AppRoutes.emergencyDetail(location),
        );
      },
    );

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_channel);
    await android?.createNotificationChannel(_chatChannel);
  }

  /// [key] identifie la notification : une nouvelle notification de même clé
  /// (même alerte, même conversation) remplace la précédente.
  /// [location] est l'écran ouvert quand on la touche.
  static Future<void> show({
    required String title,
    required String body,
    String? key,
    String? location,
    bool chat = false,
  }) {
    final channel = chat ? _chatChannel : _channel;
    final id = key != null
        ? key.hashCode & 0x7fffffff
        : DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          category: chat
              ? AndroidNotificationCategory.message
              : AndroidNotificationCategory.alarm,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: location,
    );
  }
}
