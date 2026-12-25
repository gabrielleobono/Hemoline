import '../../domain/entities/user_profile.dart';

/// Sérialisation Firestore de [UserProfile] (`users/{uid}` — cf.
/// CONTEXT.md). `role` et `verified` sont lus seulement : ils ne sont
/// modifiables que par un administrateur.
class UserProfileModel extends UserProfile {
  const UserProfileModel({
    required super.uid,
    required super.displayName,
    required super.email,
    required super.phone,
    required super.country,
    required super.city,
    required super.region,
    required super.verified,
    required super.isDonor,
    super.role,
  });

  factory UserProfileModel.fromFirestore(
    String uid,
    Map<String, dynamic> data,
  ) {
    return UserProfileModel(
      uid: uid,
      displayName: data['displayName'] as String? ?? 'Utilisateur NkulSanté',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      country: data['country'] as String? ?? '',
      city: data['city'] as String? ?? '',
      region: data['region'] as String? ?? '',
      verified: data['verified'] as bool? ?? false,
      isDonor: data['isDonor'] as bool? ?? false,
      role: data['role'] as String? ?? 'citizen',
    );
  }
}
