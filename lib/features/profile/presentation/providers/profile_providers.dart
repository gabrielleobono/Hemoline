import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/firestore_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/data/staff_application_repository.dart';
import '../../data/models/donor_profile.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(firestoreProvider));
});

final userProfileProvider = StreamProvider<UserProfile?>((ref) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* ref.watch(profileRepositoryProvider).watchUser(uid);
});

final staffApplicationProvider = StreamProvider<StaffApplication?>((
  ref,
) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* StaffApplicationRepository().watch(uid);
});

final donorProfileProvider = StreamProvider<DonorProfile?>((ref) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* ref.watch(profileRepositoryProvider).watchDonor(uid);
});

/// Alertes publiées par l'utilisateur courant (pour la carte statistiques).
final myAlertsCountProvider = StreamProvider<int>((ref) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* ref.watch(profileRepositoryProvider).watchMyAlertsCount(uid);
});

/// Bascule "Prêt à donner" de la carte "Engagement Donneur".
class DonorAvailabilityController {
  DonorAvailabilityController(this._ref);

  final Ref _ref;

  Future<void> setAvailable(bool available) async {
    final uid = await _ref.read(currentUserIdProvider.future);
    await _ref
        .read(profileRepositoryProvider)
        .setDonorAvailability(uid, available);
  }

  Future<void> setLastDonation(DateTime date) async {
    final uid = await _ref.read(currentUserIdProvider.future);
    await _ref.read(profileRepositoryProvider).setLastDonation(uid, date);
  }

  Future<void> setBloodGroup(String? bloodGroup) async {
    final uid = await _ref.read(currentUserIdProvider.future);
    await _ref
        .read(profileRepositoryProvider)
        .updateBloodGroup(uid, bloodGroup);
  }
}

final donorAvailabilityControllerProvider =
    Provider<DonorAvailabilityController>(
      (ref) => DonorAvailabilityController(ref),
    );

/// Création du profil (écran "Compléter mon profil", nouveau compte).
class ProfileCreationController {
  ProfileCreationController(this._ref);

  final Ref _ref;

  Future<void> createProfile({
    required String displayName,
    required String phone,
    required String country,
    required String city,
    required String region,
    required bool isDonor,
    String? bloodGroup,
  }) async {
    final uid = await _ref.read(currentUserIdProvider.future);
    final authUser = _ref.read(authRepositoryProvider).currentUser;
    await _ref
        .read(profileRepositoryProvider)
        .createProfile(
          uid: uid,
          displayName: displayName,
          email: authUser?.email ?? '',
          phone: phone,
          country: country,
          city: city,
          region: region,
          isDonor: isDonor,
          bloodGroup: bloodGroup,
        );
  }
}

final profileCreationControllerProvider = Provider<ProfileCreationController>(
  (ref) => ProfileCreationController(ref),
);

/// Modification de la localisation (écran "Modifier ma localisation").
class ProfileLocationController {
  ProfileLocationController(this._ref);

  final Ref _ref;

  Future<void> updateLocation({
    required String country,
    required String city,
    required String region,
  }) async {
    final uid = await _ref.read(currentUserIdProvider.future);
    await _ref
        .read(profileRepositoryProvider)
        .updateLocation(uid: uid, country: country, city: city, region: region);

    // Notifie Riverpod que le profil a changé pour recharger aussitôt les flux dépendants
    _ref.invalidate(userProfileProvider);
  }
}

final profileLocationControllerProvider = Provider<ProfileLocationController>(
  (ref) => ProfileLocationController(ref),
);
