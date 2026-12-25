import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../router/app_router.dart';
import 'local_notifications_service.dart';

/// Notifications push FCM.
///
/// Le jeton de l'appareil est enregistré dans `users/{uid}.fcmTokens` : c'est
/// là que le back-office NkulSanté le lit pour cibler les donneurs compatibles
/// d'une zone (alerte sang, annonce). L'envoi est toujours fait côté serveur.
///
/// - app fermée ou en arrière-plan : Android/iOS affichent eux-mêmes la
///   notification (message FCM avec bloc `notification`) ;
/// - app au premier plan : FCM ne l'affiche pas, on passe par
///   [LocalNotificationsService] ;
/// - toucher la notification ouvre l'alerte (`data.alertId`), ou la
///   conversation pour un message (`data.type == 'chat'`).
abstract final class PushNotificationsService {
  static final _messaging = FirebaseMessaging.instance;

  static StreamSubscription<String>? _refreshSub;
  static String? _registeredUid;

  /// Ouverture de l'écran visé par une notification touchée (chemin du
  /// routeur). Branché au démarrage.
  static void Function(String location)? onOpen;

  /// Conversation affichée à l'écran (`alertId/donorUid`) : ses messages ne
  /// déclenchent pas de bannière, comme dans une messagerie.
  static String? activeConversation;

  static String conversationKey(String alertId, String donorUid) =>
      '$alertId/$donorUid';

  /// Écran à ouvrir pour une notification, ou `null`.
  static String? locationFor(Map<String, dynamic> data) {
    final alertId = data['alertId'];
    if (alertId is! String || alertId.isEmpty) return null;
    final donorUid = data['donorUid'];
    if (data['type'] == 'chat' && donorUid is String && donorUid.isNotEmpty) {
      return AppRoutes.alertChat(alertId, donorUid);
    }
    return AppRoutes.emergencyDetail(alertId);
  }

  static Future<void> initialize() async {
    FirebaseMessaging.onMessage.listen(_showForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleOpened);

    // App lancée depuis une notification alors qu'elle était fermée.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _handleOpened(initial);

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: false, // affichée par LocalNotificationsService
      badge: true,
      sound: false,
    );
  }

  /// Demande la permission (Android 13+, iOS) puis enregistre le jeton de cet
  /// appareil pour [uid]. Sans effet si déjà fait pour cet utilisateur.
  ///
  /// Le document `users/{uid}` doit exister (profil complété) : les règles
  /// Firestore n'autorisent qu'une mise à jour, jamais une création ici.
  static Future<void> registerDevice(String uid) async {
    if (_registeredUid == uid) return;

    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      final token = await _messaging.getToken();
      if (token == null) return;
      await _addToken(uid, token);
      _registeredUid = uid;

      await _refreshSub?.cancel();
      _refreshSub = _messaging.onTokenRefresh.listen(
        (fresh) => _addToken(uid, fresh),
      );
    } catch (error) {
      // Pas de push (Play Services absent, réseau…) : l'app reste utilisable
      // et retentera au prochain démarrage.
      debugPrint('FCM : enregistrement impossible ($error)');
    }
  }

  /// À appeler AVANT la déconnexion ou la suppression du compte : cet
  /// appareil ne doit plus recevoir les alertes destinées à ce compte.
  static Future<void> unregisterDevice() async {
    final uid = _registeredUid;
    await _refreshSub?.cancel();
    _refreshSub = null;
    _registeredUid = null;
    if (uid == null) return;

    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
      }
      await _messaging.deleteToken();
    } catch (error) {
      // Le back-office purge de toute façon les jetons invalides à l'envoi.
      debugPrint('FCM : désinscription incomplète ($error)');
    }
  }

  static Future<void> _addToken(String uid, String token) {
    return FirebaseFirestore.instance.collection('users').doc(uid).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
    });
  }

  static void _showForeground(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    final data = message.data;
    final chat = data['type'] == 'chat';
    final key = chat
        ? conversationKey('${data['alertId']}', '${data['donorUid']}')
        : data['alertId'] as String?;
    if (chat && key == activeConversation) return;
    LocalNotificationsService.show(
      title: notification.title ?? 'NkulSanté',
      body: notification.body ?? '',
      key: key,
      location: locationFor(data),
      chat: chat,
    );
  }

  static void _handleOpened(RemoteMessage message) {
    final location = locationFor(message.data);
    if (location != null) onOpen?.call(location);
  }
}
