import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nkulsante/core/services/push_notifications_service.dart';
import 'package:nkulsante/core/utils/trip.dart';
import 'package:nkulsante/features/blood_requests/data/models/donor_response.dart';

void main() {
  group('DonorResponse', () {
    final t0 = DateTime(2026, 12, 18, 10);
    final t1 = t0.add(const Duration(minutes: 5));

    DonorResponse response({
      String sender = 'author',
      DateTime? lastAt,
      DateTime? donorReadAt,
      DateTime? creatorReadAt,
    }) => DonorResponse.fromFirestore('donor', {
      'status': 'coming',
      'donorName': 'Paul',
      'donorBloodGroup': 'O+',
      'lastSenderId': sender,
      'lastMessage': 'Bonjour',
      if (lastAt != null) 'lastMessageAt': Timestamp.fromDate(lastAt),
      if (donorReadAt != null) 'donorReadAt': Timestamp.fromDate(donorReadAt),
      if (creatorReadAt != null)
        'creatorReadAt': Timestamp.fromDate(creatorReadAt),
    });

    test('un message de l’autre, jamais ouvert, est non lu', () {
      expect(response(lastAt: t1).hasUnreadFor('donor'), isTrue);
      expect(response(lastAt: t1).hasUnreadFor('author'), isFalse);
    });

    test('lu une fois la conversation ouverte après le message', () {
      expect(
        response(lastAt: t1, donorReadAt: t1).hasUnreadFor('donor'),
        isFalse,
      );
      expect(
        response(lastAt: t1, donorReadAt: t0).hasUnreadFor('donor'),
        isTrue,
      );
    });

    test('côté auteur, le non-lu suit son propre accusé de lecture', () {
      final fromDonor = response(
        sender: 'donor',
        lastAt: t1,
        creatorReadAt: t0,
      );
      expect(fromDonor.hasUnreadFor('author'), isTrue);
      expect(fromDonor.hasUnreadFor('donor'), isFalse);
    });

    test('sans message, rien à lire ; statut par défaut « en route »', () {
      final r = DonorResponse.fromFirestore('donor', const {});
      expect(r.hasUnreadFor('author'), isFalse);
      expect(r.isComing, isTrue);
      expect(r.label, 'Donneur');
      expect(response().label, 'Paul · O+');
    });
  });

  group('Trip', () {
    test('sur place en deçà de 150 m', () {
      expect(Trip.label(0.05), 'Vous êtes sur place');
      expect(Trip.distance(0), 'Sur place');
    });

    test('distance et durée en ville', () {
      expect(Trip.label(2.5), '2,5 km · env. 10 min');
      expect(Trip.distance(12.4), '12 km');
      expect(Trip.label(30), '30 km · env. 2 h 00');
    });

    test('une position absente (0, 0) ne donne pas 0 km', () {
      expect(Trip.km(null, const GeoPoint(4, 9)), isNull);
    });
  });

  group('Notifications', () {
    test('un message ouvre la conversation, le reste ouvre l’alerte', () {
      expect(
        PushNotificationsService.locationFor({
          'type': 'chat',
          'alertId': 'al1',
          'donorUid': 'd1',
        }),
        '/chat/al1/d1',
      );
      expect(
        PushNotificationsService.locationFor({
          'type': 'alert_response',
          'alertId': 'al1',
          'donorUid': 'd1',
        }),
        '/emergencies/al1',
      );
      expect(PushNotificationsService.locationFor({'type': 'chat'}), isNull);
    });
  });
}
