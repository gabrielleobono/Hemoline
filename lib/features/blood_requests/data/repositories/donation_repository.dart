import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/api/nkulsante_api.dart';
import '../models/chat_message.dart';
import '../models/donor_response.dart';

/// Ce que l'auteur de l'alerte sait de l'engagement d'un donneur.
enum CreatorNotice {
  /// Notification push remise à son téléphone.
  notified,

  /// Pas de téléphone joignable : il le verra en ouvrant son alerte.
  inApp,

  /// Engagement enregistré sur l'appareil, envoyé au retour du réseau.
  queued,
}

/// Engagement des donneurs sur une alerte et conversation privée entre
/// l'auteur de l'alerte et chaque donneur.
///
/// Les écritures passent par Firestore (règles de sécurité, mode hors ligne).
/// L'API NkulSanté est ensuite appelée pour envoyer la notification push : elle
/// relit le document côté serveur, l'app ne lui transmet que des identifiants.
class DonationRepository {
  DonationRepository(
    this._firestore, {
    http.Client? client,
    Future<Map<String, String>?> Function()? headersProvider,
  }) : _client = client ?? http.Client(),
       _headers = headersProvider ?? NkulSanteApi.authHeaders;

  final FirebaseFirestore _firestore;
  final http.Client _client;
  final Future<Map<String, String>?> Function() _headers;

  /// Longueur de l'aperçu du dernier message gardé sur la réponse.
  static const _previewLength = 120;

  CollectionReference<Map<String, dynamic>> _responses(String alertId) =>
      _firestore.collection('bloodAlerts').doc(alertId).collection('responses');

  CollectionReference<Map<String, dynamic>> _messages(
    String alertId,
    String donorUid,
  ) => _responses(alertId).doc(donorUid).collection('messages');

  /// Engagement de [donorUid] sur l'alerte (`null` s'il ne s'est pas engagé).
  Stream<DonorResponse?> watchResponse(String alertId, String donorUid) {
    return _responses(alertId)
        .doc(donorUid)
        .snapshots()
        .map(
          (doc) => doc.exists
              ? DonorResponse.fromFirestore(doc.id, doc.data()!)
              : null,
        );
  }

  /// Tous les donneurs engagés (lisible par l'auteur de l'alerte seulement) :
  /// messages non lus d'abord, puis les plus récents.
  Stream<List<DonorResponse>> watchResponses(String alertId, String viewerUid) {
    return _responses(alertId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => DonorResponse.fromFirestore(d.id, d.data()))
          .toList();
      DateTime last(DonorResponse r) =>
          r.lastMessageAt ?? r.respondedAt ?? DateTime(2000);
      list.sort((a, b) {
        final unread = (b.hasUnreadFor(viewerUid) ? 1 : 0).compareTo(
          a.hasUnreadFor(viewerUid) ? 1 : 0,
        );
        if (unread != 0) return unread;
        final cancelled = (a.isCancelled ? 1 : 0).compareTo(
          b.isCancelled ? 1 : 0,
        );
        return cancelled != 0 ? cancelled : last(b).compareTo(last(a));
      });
      return list;
    });
  }

  /// « Je pars donner » : enregistre l'engagement puis prévient l'auteur de
  /// l'alerte. Un donneur qui avait annulé peut se réengager : il est alors
  /// de nouveau signalé.
  Future<CreatorNotice> commit({
    required String alertId,
    required String donorUid,
    required String donorName,
    required String donorBloodGroup,
  }) async {
    final write = _responses(alertId).doc(donorUid).set({
      'status': DonorResponse.coming,
      'eta': Timestamp.now(),
      'respondedAt': FieldValue.serverTimestamp(),
      'donorName': donorName,
      'donorBloodGroup': donorBloodGroup,
      'creatorNotified': FieldValue.delete(),
    }, SetOptions(merge: true));

    try {
      await write.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      // Hors ligne : Firestore garde l'écriture et l'enverra seul ; le
      // back-office préviendra l'auteur à sa réception.
      return CreatorNotice.queued;
    }

    final status = await _post('alerts/$alertId/responses/notify');
    return switch (status) {
      'notified' || 'already' => CreatorNotice.notified,
      null => CreatorNotice.queued, // le back-office prendra le relais
      _ => CreatorNotice.inApp,
    };
  }

  /// « Je ne peux plus venir » (donneur) ou « Don reçu » (auteur).
  Future<void> setStatus(String alertId, String donorUid, String status) {
    return _responses(alertId).doc(donorUid).update({'status': status});
  }

  Stream<List<ChatMessage>> watchMessages(String alertId, String donorUid) {
    return _messages(alertId, donorUid)
        .orderBy('createdAt')
        .limitToLast(300)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(ChatMessage.fromSnapshot).toList());
  }

  /// Envoie un message. Il s'affiche tout de suite (écriture locale) et part
  /// dès que le réseau le permet ; la notification suit la confirmation.
  void send({
    required String alertId,
    required String donorUid,
    required String senderId,
    required String text,
  }) {
    final body = text.trim();
    if (body.isEmpty) return;
    final message = _messages(alertId, donorUid).doc();
    final preview = body.length > _previewLength
        ? '${body.substring(0, _previewLength - 1)}…'
        : body;
    final readField = senderId == donorUid ? 'donorReadAt' : 'creatorReadAt';

    final batch = _firestore.batch()
      ..set(message, {
        'senderId': senderId,
        'text': body,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..update(_responses(alertId).doc(donorUid), {
        'lastMessage': preview,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderId': senderId,
        readField: FieldValue.serverTimestamp(),
      });

    batch
        .commit()
        .then(
          (_) => _post(
            'alerts/$alertId/chats/$donorUid/messages/${message.id}/notify',
          ),
        )
        .catchError((Object error) {
          debugPrint('Message non envoyé ($error)');
          return null;
        });
  }

  /// Marque la conversation comme lue par [readerUid].
  Future<void> markRead(String alertId, String donorUid, String readerUid) {
    final field = readerUid == donorUid ? 'donorReadAt' : 'creatorReadAt';
    return _responses(
      alertId,
    ).doc(donorUid).update({field: FieldValue.serverTimestamp()});
  }

  /// Appel de l'API NkulSanté ; renvoie le `status` de la réponse, ou `null`
  /// si l'appel n'a pas abouti (le back-office rattrape les engagements).
  Future<String?> _post(String path) async {
    try {
      final url = NkulSanteApi.endpoint(path);
      final headers = await _headers();
      if (url.isEmpty || headers == null) return null;
      final response = await _client
          .post(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        debugPrint('Notification refusée (${response.statusCode}) : $path');
        return null;
      }
      final body = jsonDecode(response.body);
      return body is Map && body['status'] is String
          ? body['status'] as String
          : null;
    } catch (error) {
      debugPrint('Notification impossible ($error)');
      return null;
    }
  }
}
