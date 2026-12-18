import '../../data/models/donor_profile.dart';
import '../entities/user_profile.dart';

/// Accès abstrait au profil citoyen. [ProfileRepositoryImpl] est la seule
/// classe qui importe Firestore pour `users`/`donors`.
abstract class ProfileRepository {
  Stream<UserProfile?> watchUser(String uid);

  Stream<DonorProfile?> watchDonor(String uid);

  /// Alertes publiées par cet utilisateur (carte statistiques du Profil).
  Stream<int> watchMyAlertsCount(String uid);

  /// Bascule "Prêt à donner" — crée `donors/{uid}` au premier passage à
  /// `true` et répercute l'état sur `users/{uid}.isDonor`.
  Future<void> setDonorAvailability(String uid, bool available);

  /// Enregistre la date du dernier don (règle des 90 jours entre deux dons).
  Future<void> setLastDonation(String uid, DateTime date);

  /// Ajoute, modifie ou efface le groupe sanguin déclaré dans `donors/{uid}`.
  Future<void> updateBloodGroup(String uid, String? bloodGroup);

  /// Complète le profil après connexion Google ; le téléphone est une donnée
  /// de contact saisie dans le profil et non un facteur d'authentification.
  Future<void> createProfile({
    required String uid,
    required String displayName,
    required String email,
    required String phone,
    required String country,
    required String city,
    required String region,
    required bool isDonor,
    String? bloodGroup,
  });

  /// Met à jour uniquement la localisation (écran "Modifier ma
  /// localisation" du Profil) — ex: un donneur qui déménage, ou un profil
  /// créé avant l'ajout du champ région.
  Future<void> updateLocation({
    required String uid,
    required String country,
    required String city,
    required String region,
  });
}
