/// Profil utilisateur (entité métier).
///
/// Tous les comptes sont créés en `citizen`. Seul un administrateur (back-office,
/// Admin SDK) peut passer un compte en `medical_staff` ou `pharmacist` et le
/// marquer `verified` : l'app ne fait que lire ces deux champs, elle ne les
/// écrit jamais (les règles Firestore l'interdisent).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.country,
    required this.city,
    required this.region,
    required this.verified,
    required this.isDonor,
    this.role = 'citizen',
  });

  final String uid;
  final String displayName;
  final String email;
  final String phone;
  final String country;
  final String city;
  final String region;
  final bool verified;
  final bool isDonor;

  /// `citizen`, `medical_staff` ou `pharmacist`.
  final String role;

  /// Soignant dont le compte a été vérifié par un administrateur : ses alertes
  /// portent le badge « Alerte médicale vérifiée » (cf. firestore.rules,
  /// `isVerifiedMedicalStaff`).
  bool get isVerifiedMedicalStaff => role == 'medical_staff' && verified;

  /// Compte déclaré soignant mais pas encore vérifié par l'équipe.
  bool get isPendingMedicalStaff => role == 'medical_staff' && !verified;
}
