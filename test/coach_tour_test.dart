import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nkulsante/core/services/app_prefs.dart';
import 'package:nkulsante/core/widgets/coach_tour.dart';
import 'package:nkulsante/features/onboarding/presentation/app_tour.dart';

void main() {
  final first = GlobalKey();
  final second = GlobalKey();
  final absent = GlobalKey();

  Widget page({required Widget overlay, VoidCallback? onTargetTap}) {
    return MaterialApp(
      home: Stack(
        children: [
          Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  key: first,
                  onPressed: onTargetTap,
                  child: const Text('Bouton A'),
                ),
                const Spacer(),
                Text('Bouton B', key: second),
              ],
            ),
          ),
          overlay,
        ],
      ),
    );
  }

  List<CoachStep> steps() => [
    CoachStep(target: first, title: 'Étape A', body: 'Texte A'),
    CoachStep(target: absent, title: 'Absente', body: 'Jamais montrée'),
    CoachStep(target: second, title: 'Étape B', body: 'Texte B'),
  ];

  Future<void> settle(WidgetTester tester) async {
    // L'anneau pulse en boucle : pumpAndSettle ne se terminerait jamais.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('CoachTour', () {
    testWidgets('enchaîne les étapes au toucher, saute un élément absent, '
        'puis se termine une seule fois', (tester) async {
      var finished = 0;
      var targetTaps = 0;
      await tester.pumpWidget(
        page(
          onTargetTap: () => targetTaps++,
          overlay: Positioned.fill(
            child: CoachTour(steps: steps(), onFinished: () => finished++),
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Étape A'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Suivant'), findsOneWidget);

      // Toucher l'élément éclairé avance le tutoriel sans déclencher l'action.
      await tester.tapAt(tester.getCenter(find.byKey(first)));
      await settle(tester);
      expect(targetTaps, 0);
      expect(find.text('Absente'), findsNothing);
      expect(find.text('Étape B'), findsOneWidget);
      expect(find.text("C'est parti"), findsOneWidget);
      expect(finished, 0);

      await tester.tap(find.text("C'est parti"));
      await settle(tester);
      expect(finished, 1);
    });

    testWidgets('« Passer » termine le tutoriel dès la première étape', (
      tester,
    ) async {
      var finished = 0;
      await tester.pumpWidget(
        page(
          overlay: Positioned.fill(
            child: CoachTour(steps: steps(), onFinished: () => finished++),
          ),
        ),
      );
      await settle(tester);

      await tester.tap(find.text('Passer'));
      await settle(tester);
      expect(finished, 1);
    });
  });

  group('AppTourHost', () {
    Widget host({required VoidCallback onShowHome}) {
      return MaterialApp(
        home: Stack(
          children: [
            Scaffold(body: Text('Ville', key: AppTour.zoneKey)),
            AppTourHost(onShowHome: onShowHome),
          ],
        ),
      );
    }

    testWidgets('se montre à la première arrivée, puis plus jamais', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await AppPrefs.init();
      var shownHome = 0;

      await tester.pumpWidget(host(onShowHome: () => shownHome++));
      await tester.pump(const Duration(milliseconds: 700));
      await settle(tester);
      expect(shownHome, 1);
      expect(find.text('Votre ville'), findsOneWidget);
      expect(AppPrefs.tourDone, isFalse);

      await tester.tap(find.text('Passer'));
      await settle(tester);
      expect(find.text('Votre ville'), findsNothing);
      expect(AppPrefs.tourDone, isTrue);

      // Nouveau lancement de l'app sur le même appareil.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(onShowHome: () => shownHome++));
      await tester.pump(const Duration(milliseconds: 700));
      await settle(tester);
      expect(shownHome, 1);
      expect(find.text('Votre ville'), findsNothing);
    });
  });
}
