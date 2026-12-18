import 'package:cloud_firestore/cloud_firestore.dart';

/// Message de la conversation entre l'auteur d'une alerte et un donneur :
/// `bloodAlerts/{alertId}/responses/{donorUid}/messages/{id}`.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.pending = false,
  });

  /// Longueur maximale d'un message (cf. firestore.rules).
  static const maxLength = 1000;

  final String id;
  final String senderId;
  final String text;

  /// Heure du serveur, ou estimation locale tant que le message n'est pas
  /// encore parti.
  final DateTime sentAt;

  /// Écrit sur l'appareil mais pas encore confirmé par le serveur.
  final bool pending;

  factory ChatMessage.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    // Heure du serveur encore inconnue tant que le message n'est pas parti :
    // l'heure de l'appareil en tient lieu.
    final at = data['createdAt'];
    return ChatMessage(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      sentAt: at is Timestamp ? at.toDate() : DateTime.now(),
      pending: doc.metadata.hasPendingWrites,
    );
  }
}
