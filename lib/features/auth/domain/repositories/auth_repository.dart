import '../entities/user_entity.dart';

/// Accès abstrait à l'authentification. [AuthRepositoryImpl] est la seule
/// classe de l'app qui importe `firebase_auth` et `google_sign_in` — tout le
/// reste (écrans, providers) passe par cette interface.
abstract class AuthRepository {
  Stream<UserEntity?> authStateChanges();

  UserEntity? get currentUser;

  /// Connexion avec un compte Google. Renvoie `null` si l'utilisateur ferme
  /// le sélecteur de compte sans choisir.
  ///
  /// Si une session invité (anonyme) est ouverte, elle est rattachée au
  /// compte Google : l'utilisateur garde le même `uid` et ce qu'il a déjà
  /// fait en invité.
  Future<UserEntity?> signInWithGoogle();

  /// Identité de repli tant que personne n'est connecté (navigation
  /// invité, actions nécessitant un `uid` stable).
  Future<UserEntity> signInAnonymously();

  Future<void> signOut();

  /// Supprime le compte Firebase de l'utilisateur connecté. Si Firebase
  /// exige une connexion récente, redemande le compte Google puis réessaie.
  /// Renvoie `false` si l'utilisateur annule cette reconnexion.
  Future<bool> deleteAccount();
}
