import 'package:flutter/material.dart';

import '../../../core/services/app_prefs.dart';
import '../../../core/widgets/coach_tour.dart';

/// Tutoriel guidé de l'accueil, montré une seule fois par appareil, à la
/// première arrivée sur l'accueil (avec ou sans compte).
abstract final class AppTour {
  // Éléments mis en lumière, dans l'ordre des étapes.
  static final zoneKey = GlobalKey(debugLabel: 'tour-zone');
  static final urgenciesKey = GlobalKey(debugLabel: 'tour-urgencies');
  static final alertKey = GlobalKey(debugLabel: 'tour-alert');
  static final scanKey = GlobalKey(debugLabel: 'tour-scan');
  static final pharmaciesTabKey = GlobalKey(debugLabel: 'tour-pharmacies');
  static final profileTabKey = GlobalKey(debugLabel: 'tour-profile');

  static List<CoachStep> get steps => [
    CoachStep(
      target: zoneKey,
      title: 'Votre ville',
      body:
          'Les urgences et les pharmacies affichées sont celles de votre '
          'ville. Touchez ici pour en changer.',
    ),
    CoachStep(
      target: urgenciesKey,
      title: 'Les urgences en cours',
      body:
          'Le nombre de demandes de sang près de vous. Touchez pour voir '
          'qui a besoin de vous.',
    ),
    CoachStep(
      target: alertKey,
      title: 'Lancer une alerte',
      body:
          'Un proche a besoin de sang ? Prévenez les donneurs compatibles '
          'autour de vous.',
    ),
    CoachStep(
      target: scanKey,
      title: 'Scanner une ordonnance',
      body:
          'Prenez-la en photo : NkulSanté lit vos médicaments et vous '
          'oriente vers les pharmacies.',
    ),
    CoachStep(
      target: pharmaciesTabKey,
      title: 'Pharmacies de garde',
      body: 'Trouvez celle qui est ouverte ou de garde, maintenant.',
    ),
    CoachStep(
      target: profileTabKey,
      title: 'Votre profil',
      body:
          'Votre groupe sanguin, vos alertes et le guide du donneur sont '
          'ici.',
    ),
  ];
}

/// À placer au-dessus de la coquille de navigation : affiche le tutoriel à
/// la première arrivée, sur l'onglet Accueil.
class AppTourHost extends StatefulWidget {
  const AppTourHost({super.key, required this.onShowHome});

  /// Ramène sur l'onglet Accueil, où se trouvent les éléments à montrer.
  final VoidCallback onShowHome;

  @override
  State<AppTourHost> createState() => _AppTourHostState();
}

class _AppTourHostState extends State<AppTourHost> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (AppPrefs.tourDone) return;
    // Laisse l'accueil s'afficher avant d'assombrir l'écran.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted || AppPrefs.tourDone) return;
      // Une autre page (connexion, détail d'une alerte ouverte depuis une
      // notification…) recouvre l'accueil : on réessaiera au prochain passage.
      if (ModalRoute.of(context)?.isCurrent == false) return;
      widget.onShowHome();
      setState(() => _visible = true);
    });
  }

  void _finish() {
    AppPrefs.setTourDone();
    if (mounted) setState(() => _visible = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Positioned.fill(
      child: CoachTour(steps: AppTour.steps, onFinished: _finish),
    );
  }
}
