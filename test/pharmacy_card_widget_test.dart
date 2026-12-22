import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitallink/features/pharmacy/data/models/opening_hours.dart';
import 'package:vitallink/features/pharmacy/data/models/pharmacy.dart';
import 'package:vitallink/features/pharmacy/presentation/widgets/pharmacy_card.dart';

void main() {
  group('PharmacyCard Widget Tests', () {
    testWidgets(
      'Affiche le nom, l adresse et le statut De garde quand isOnDuty est true',
      (WidgetTester tester) async {
        const pharmacy = Pharmacy(
          id: 'test_1',
          name: 'Pharmacie Centrale',
          address: 'Rue des Palmiers, Cotonou',
          neighborhood: 'Cadjehoun',
          phoneNumber: '+229 97 00 00 00',
          latitude: 6.36,
          longitude: 2.42,
          isOnDuty: true,
          dutySchedule: '24h/24',
          distanceInMeters: 400,
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: PharmacyCard(pharmacy: pharmacy)),
          ),
        );

        // Verifie que le nom de la pharmacie est bien affiche
        expect(find.text('Pharmacie Centrale'), findsOneWidget);

        // Verifie que l adresse et la distance sont presentes
        expect(find.text('400 m • Rue des Palmiers, Cotonou'), findsOneWidget);

        // Verifie le statut de garde et ses horaires
        expect(find.text('De garde'), findsOneWidget);
        expect(find.text('24h/24'), findsOneWidget);

        // Verifie les actions : appel, itineraire, WhatsApp
        expect(find.text('Appeler'), findsOneWidget);
        expect(find.byTooltip('Itinéraire'), findsOneWidget);
        expect(find.byTooltip('WhatsApp'), findsOneWidget);
      },
    );

    testWidgets('Hors garde : statut calculé depuis les horaires', (
      WidgetTester tester,
    ) async {
      final pharmacy = Pharmacy(
        id: 'test_2',
        name: 'Pharmacie Du Boulevard',
        address: 'Avenue Jean Paul II',
        neighborhood: 'Haie Vive',
        phoneNumber: '+229 96 00 00 00',
        latitude: 6.37,
        longitude: 2.41,
        isOnDuty: false,
        dutySchedule: '',
        openingHours: OpeningHours.fromFirestore({
          for (final k in OpeningHours.keys) k: OpeningHours.allDay,
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PharmacyCard(pharmacy: pharmacy)),
        ),
      );

      expect(find.text('Ouverte'), findsOneWidget);
      expect(find.text('24 h/24'), findsOneWidget);

      await tester.tap(find.text('Horaires de la semaine'));
      await tester.pumpAndSettle();
      expect(find.text('Lundi'), findsOneWidget);
      expect(find.text('24 h/24'), findsNWidgets(8));
    });

    testWidgets('Sans horaires ni garde : horaires non renseignés', (
      WidgetTester tester,
    ) async {
      const pharmacy = Pharmacy(
        id: 'test_3',
        name: 'Pharmacie Sans Horaires',
        address: 'Rue 1',
        neighborhood: 'Akwa',
        phoneNumber: '+237 699 00 00 00',
        latitude: 4.05,
        longitude: 9.7,
        isOnDuty: false,
        dutySchedule: '',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PharmacyCard(pharmacy: pharmacy)),
        ),
      );

      expect(find.text('Horaires non renseignés'), findsOneWidget);
      expect(find.text('Horaires de la semaine'), findsNothing);
    });
  });
}
