import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/push_notifications_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(ref.watch(firebaseAuthProvider));
});

/// Flux de l'utilisateur connecté (`null` si déconnecté) — utilisé par le
/// routeur pour décider entre Sign In, Compléter le profil et Accueil.
final authStateProvider = StreamProvider<UserEntity?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Id de l'utilisateur courant, toujours non-null.
///
/// Tant qu'aucun numéro n'est vérifié, on se connecte anonymement pour avoir
/// un identifiant stable (navigation invité, engagement donneur). Firebase
/// permet nativement de migrer un compte anonyme vers un vrai compte plus
/// tard, donc ceci n'est pas jetable.
///
/// Dépend de [authStateProvider] (pas d'un simple accès à
/// `repository.currentUser`) pour se recalculer à chaque connexion/
/// déconnexion, plutôt que de rester figé sur l'ancien uid.
final currentUserIdProvider = FutureProvider<String>((ref) async {
  final authUser = await ref.watch(authStateProvider.future);
  if (authUser != null) return authUser.uid;
  final repository = ref.watch(authRepositoryProvider);
  final user = await repository.signInAnonymously();
  return user.uid;
});

/// Connexion Google, déconnexion et suppression — seul point d'entrée vers
/// l'authentification pour les écrans : ils n'appellent jamais
/// `FirebaseAuth.instance` eux-mêmes, uniquement ce contrôleur.
///
/// La connexion par SMS a été retirée : chaque code envoyé est facturé par
/// Firebase, alors que la connexion Google est gratuite.
class AuthController {
  AuthController(this._ref);

  final Ref _ref;

  /// Renvoie `null` si l'utilisateur a fermé le sélecteur de compte.
  Future<UserEntity?> signInWithGoogle() {
    return _ref.read(authRepositoryProvider).signInWithGoogle();
  }

  /// Retire d'abord le jeton push de cet appareil : il ne doit plus recevoir
  /// les alertes destinées à ce compte.
  Future<void> signOut() async {
    await PushNotificationsService.unregisterDevice();
    await _ref.read(authRepositoryProvider).signOut();
  }

  /// Renvoie `false` si l'utilisateur a annulé la reconnexion demandée par
  /// Firebase : le compte existe toujours.
  Future<bool> deleteAccount() async {
    final repository = _ref.read(authRepositoryProvider);
    final uid = repository.currentUser?.uid;
    await PushNotificationsService.unregisterDevice();
    var deleted = false;
    try {
      deleted = await repository.deleteAccount();
      return deleted;
    } finally {
      // Compte toujours là (annulation ou erreur) : il doit continuer à
      // recevoir les alertes.
      if (!deleted && uid != null) {
        await PushNotificationsService.registerDevice(uid);
      }
    }
  }
}

final authControllerProvider = Provider<AuthController>((ref) {
  return AuthController(ref);
});
