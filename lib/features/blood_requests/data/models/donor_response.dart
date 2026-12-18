import 'package:cloud_firestore/cloud_firestore.dart';

/// Engagement d'un donneur sur une alerte ("Je viens donner") :
/// `bloodAlerts/{alertId}/responses/{donorUid}`.
///
/// Le document porte aussi l'aperçu de la conversation entre l'auteur de
/// l'alerte et ce donneur (dernier message, accusés de lecture), pour afficher
/// la liste des donneurs sans lire chaque conversation.
class DonorResponse {
  const DonorResponse({
    required this.donorUid,
    required this.status,
    this.donorName = '',
    this.donorBloodGroup = '',
    this.respondedAt,
    this.creatorNotified = false,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastSenderId = '',
    this.donorReadAt,
    this.creatorReadAt,
  });

  static const coming = 'coming';
  static const donated = 'donated';
  static const cancelled = 'cancelled';

  final String donorUid;

  /// [coming], [donated] ou [cancelled].
  final String status;
  final String donorName;
  final String donorBloodGroup;
  final DateTime? respondedAt;

  /// Posé par le back-office une fois l'auteur de l'alerte notifié.
  final bool creatorNotified;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastSenderId;
  final DateTime? donorReadAt;
  final DateTime? creatorReadAt;

  bool get isComing => status == coming;
  bool get isDonated => status == donated;
  bool get isCancelled => status == cancelled;

  /// Nom affiché à l'auteur de l'alerte, ex. « Paul · O+ ».
  String get label {
    final name = donorName.trim().isEmpty ? 'Donneur' : donorName.trim();
    return donorBloodGroup.isEmpty ? name : '$name · $donorBloodGroup';
  }

  bool get hasMessages => lastMessageAt != null;

  /// Message reçu par [uid] et pas encore lu.
  bool hasUnreadFor(String uid) {
    final at = lastMessageAt;
    if (at == null || lastSenderId.isEmpty || lastSenderId == uid) {
      return false;
    }
    final readAt = uid == donorUid ? donorReadAt : creatorReadAt;
    return readAt == null || readAt.isBefore(at);
  }

  factory DonorResponse.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? date(String key) {
      final value = data[key];
      return value is Timestamp ? value.toDate() : null;
    }

    String text(String key) => data[key] is String ? data[key] as String : '';

    return DonorResponse(
      donorUid: id,
      status: text('status').isEmpty ? coming : text('status'),
      donorName: text('donorName'),
      donorBloodGroup: text('donorBloodGroup'),
      respondedAt: date('respondedAt'),
      creatorNotified: data['creatorNotified'] == true,
      lastMessage: text('lastMessage'),
      lastMessageAt: date('lastMessageAt'),
      lastSenderId: text('lastSenderId'),
      donorReadAt: date('donorReadAt'),
      creatorReadAt: date('creatorReadAt'),
    );
  }
}
