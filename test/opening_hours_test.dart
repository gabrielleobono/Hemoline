import 'package:flutter_test/flutter_test.dart';
import 'package:vitallink/features/pharmacy/data/models/opening_hours.dart';
import 'package:vitallink/features/pharmacy/data/models/pharmacy.dart';

/// Heure de Douala (UTC+1) le [day] décembre 2026 ; le 21 est un lundi.
DateTime douala(int day, int hour, [int minute = 0]) => DateTime.utc(
  2026,
  12,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 1));

void main() {
  final week = OpeningHours.fromFirestore({
    'mon': '08:00-20:00',
    'tue': '08:00-20:00',
    'wed': '08:00-20:00',
    'thu': '08:00-20:00',
    'fri': '08:00-20:00',
    'sat': '08:00-13:00',
    'sun': '',
  })!;

  group('OpeningHours', () {
    test('ouvert pendant la plage, avec l heure de fermeture', () {
      final s = week.statusAt(douala(21, 10));
      expect(s.isOpen, isTrue);
      expect(s.detail, 'ferme à 20 h');
    });

    test('fermé avant l ouverture : ouvre plus tard dans la journée', () {
      final s = week.statusAt(douala(21, 7, 30));
      expect(s.isOpen, isFalse);
      expect(s.detail, 'ouvre à 8 h');
    });

    test('fermé le soir : ouvre demain', () {
      expect(week.statusAt(douala(21, 21)).detail, 'ouvre demain à 8 h');
    });

    test('samedi après-midi : rouvre lundi (dimanche fermé)', () {
      final s = week.statusAt(douala(26, 15));
      expect(s.isOpen, isFalse);
      expect(s.detail, 'ouvre lundi à 8 h');
    });

    test('calcul à l heure du Cameroun, quel que soit le fuseau', () {
      // 19:30 UTC = 20:30 à Douala : fermé.
      expect(week.isOpenAt(DateTime.utc(2026, 12, 21, 19, 30)), isFalse);
      expect(week.isOpenAt(DateTime.utc(2026, 12, 21, 18, 30)), isTrue);
    });

    test('plage après minuit : ouverte jusqu au lendemain', () {
      final night = OpeningHours.fromFirestore({'mon': '20:00-02:00'})!;
      expect(night.statusAt(douala(21, 23)).detail, 'ferme demain à 2 h');
      expect(night.isOpenAt(douala(22, 1, 30)), isTrue);
      expect(night.isOpenAt(douala(22, 2)), isFalse);
    });

    test('24 h/24 et fermeture à minuit', () {
      final always = OpeningHours.fromFirestore({
        for (final k in OpeningHours.keys) k: OpeningHours.allDay,
      })!;
      expect(always.statusAt(douala(23, 3)).detail, '24 h/24');

      final late = OpeningHours.fromFirestore({'mon': '08:00-24:00'})!;
      expect(late.statusAt(douala(21, 22)).detail, 'ferme à minuit');
    });

    test('valeur absente, vide ou illisible = non renseigné', () {
      expect(OpeningHours.fromFirestore(null), isNull);
      expect(OpeningHours.fromFirestore({'mon': ''}), isNull);
      expect(OpeningHours.fromFirestore({'mon': '25:00-26:00'}), isNull);
    });

    test('formatage', () {
      expect(OpeningHours.formatRange('07:30-20:00'), '7 h 30 – 20 h');
      expect(OpeningHours.formatRange(''), 'Fermé');
      expect(OpeningHours.formatRange(OpeningHours.allDay), '24 h/24');
    });
  });

  test('Pharmacy lit openingHours depuis Firestore', () {
    final p = Pharmacy.fromMap({
      'openingHours': {'mon': '08:00-20:00'},
      'isOpen': true, // ancien champ, ignoré
    }, 'p1');
    expect(p.openingHours!.ranges.first, '08:00-20:00');
    expect(p.toMap()['openingHours'], containsPair('mon', '08:00-20:00'));
    expect(Pharmacy.fromMap({'isOpen': true}, 'p2').isOpenNow, isFalse);
  });
}
