import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/push_notifications_service.dart';
import '../../../profile/presentation/providers/profile_providers.dart';

/// Enregistre le jeton push de l'appareil dès que le profil de l'utilisateur
/// existe (`users/{uid}`), pour qu'il puisse recevoir les alertes envoyées
/// par le back-office. Un visiteur sans profil (mode invité) n'est jamais
/// inscrit. Gardé vivant par [HomeShell] pendant toute la session.
final pushRegistrationProvider = Provider<void>((ref) {
  ref.listen(userProfileProvider, (_, next) {
    final profile = next.asData?.value;
    if (profile != null) PushNotificationsService.registerDevice(profile.uid);
  }, fireImmediately: true);
});
