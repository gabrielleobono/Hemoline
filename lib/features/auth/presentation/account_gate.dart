import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';

/// Pourquoi on demande de se connecter : l'écran de connexion adapte son
/// titre et sa phrase d'explication à l'action que la personne voulait faire.
enum AccountReason { general, createAlert, donate, report, profile }

/// `true` si l'utilisateur est connecté avec un vrai compte (pas la session
/// invité anonyme créée en arrière-plan).
bool get hasAccount {
  final user = FirebaseAuth.instance.currentUser;
  return user != null && !user.isAnonymous;
}

/// À appeler juste avant une action qui exige un compte. Ouvre l'écran de
/// connexion si besoin et renvoie `true` quand on peut continuer l'action.
///
/// Tout le reste de l'app reste accessible sans compte : on ne demande de se
/// connecter qu'au moment où c'est vraiment nécessaire.
Future<bool> requireAccount(BuildContext context, AccountReason reason) async {
  if (hasAccount) return true;
  final ok = await context.push<bool>(AppRoutes.login, extra: reason);
  return ok == true && hasAccount;
}
