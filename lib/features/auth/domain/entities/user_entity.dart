/// Identité d'authentification (Firebase Auth), indépendante de Firestore.
class UserEntity {
  const UserEntity({
    required this.uid,
    this.email,
    this.displayName,
    this.phoneNumber,
    this.isAnonymous = false,
  });

  final String uid;
  final String? email;
  final String? displayName;

  /// Renseigné uniquement pour les anciens comptes créés par SMS.
  final String? phoneNumber;
  final bool isAnonymous;
}
