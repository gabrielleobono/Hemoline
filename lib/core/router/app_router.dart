import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/account_gate.dart';
import '../../features/auth/presentation/screens/complete_profile_screen.dart';
import '../../features/auth/presentation/screens/sign_in_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/staff_application_screen.dart';
import '../../features/blood_requests/presentation/screens/alert_chat_screen.dart';
import '../../features/blood_requests/presentation/screens/create_alert_screen.dart';
import '../../features/blood_requests/presentation/screens/emergency_detail_screen.dart';
import '../../features/blood_requests/presentation/screens/emergency_screen.dart';
import '../../features/donor_guide/presentation/screens/donor_guide_screen.dart';
import '../../features/home/presentation/screens/dashboard_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/home/presentation/widgets/home_shell.dart';
import '../../features/pharmacy/presentation/screens/pharmacy_list_screen.dart';
import '../../features/profile/presentation/screens/edit_location_screen.dart';
import '../../features/profile/presentation/screens/my_alerts_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/scan_ai/presentation/scan_screen.dart';

/// Chemins de navigation de l'application.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/welcome';
  static const login = '/login';
  static const completeProfile = '/complete-profile';
  static const staffApplication = '/staff-application';
  static const home = '/home';
  static const emergencies = '/emergencies';
  static const pharmacies = '/pharmacies';
  static const profile = '/profile';
  static const scan = '/scan';
  static const donorGuide = '/donor-guide';
  static const myAlerts = '/profile/my-alerts';
  static const editLocation = '/profile/edit-location';

  static const createEmergency = '/emergencies/new';
  static String emergencyDetail(String alertId) => '/emergencies/$alertId';

  /// Conversation entre l'auteur d'une alerte et un donneur engagé.
  static String alertChat(String alertId, String donorUid) =>
      '/chat/$alertId/$donorUid';
}

/// Mémorise, pour la session en cours, qu'un profil `users/{uid}` existe déjà
/// — évite de refaire un aller-retour Firestore à chaque navigation une fois
/// que [appRouter.redirect] l'a confirmé une première fois.
bool _profileConfirmed = false;

/// À appeler juste après la création réussie du profil (écran "Compléter mon
/// profil") pour que le prochain `redirect` n'essaie pas de rediriger à
/// nouveau.
void markProfileComplete() => _profileConfirmed = true;

/// À appeler lors de la déconnexion : le prochain compte connecté devra de
/// nouveau prouver qu'il a un profil.
void resetSession() => _profileConfirmed = false;

/// Écrans accessibles quel que soit l'état du compte.
const _openRoutes = {
  AppRoutes.splash,
  AppRoutes.onboarding,
  AppRoutes.login,
  AppRoutes.completeProfile,
  AppRoutes.staffApplication,
};

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  // L'app est entièrement visitable sans compte : on ne redirige jamais vers
  // la connexion. La seule redirection concerne quelqu'un qui vient de se
  // connecter avec Google sans avoir encore rempli son profil.
  redirect: (context, state) async {
    if (_profileConfirmed || _openRoutes.contains(state.matchedLocation)) {
      return null;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        _profileConfirmed = true;
        return null;
      }
      return AppRoutes.completeProfile;
    } catch (_) {
      // Auth/Firestore indisponible : ne bloque pas la navigation.
      return null;
    }
  },
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const OnboardingScreen(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    ),
    // Connexion : s'ouvre par-dessus l'écran en cours, seulement quand une
    // action l'exige. La fermer ramène exactement là où l'on était.
    GoRoute(
      path: AppRoutes.login,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        fullscreenDialog: true,
        child: SignInScreen(
          reason: state.extra is AccountReason
              ? state.extra! as AccountReason
              : AccountReason.general,
        ),
        transitionsBuilder: (context, animation, _, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.completeProfile,
      builder: (context, state) => const CompleteProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.staffApplication,
      builder: (context, state) => const StaffApplicationScreen(),
    ),
    GoRoute(
      path: AppRoutes.scan,
      builder: (context, state) => const ScanScreen(),
    ),
    GoRoute(
      path: AppRoutes.createEmergency,
      builder: (context, state) => const CreateAlertScreen(),
    ),
    GoRoute(
      path: AppRoutes.donorGuide,
      builder: (context, state) => const DonorGuideScreen(),
    ),
    GoRoute(
      path: AppRoutes.myAlerts,
      builder: (context, state) => const MyAlertsScreen(),
    ),
    GoRoute(
      path: AppRoutes.editLocation,
      builder: (context, state) => const EditLocationScreen(),
    ),
    GoRoute(
      path: '/emergencies/:alertId',
      builder: (context, state) =>
          EmergencyDetailScreen(alertId: state.pathParameters['alertId']!),
    ),
    GoRoute(
      path: '/chat/:alertId/:donorUid',
      builder: (context, state) => AlertChatScreen(
        alertId: state.pathParameters['alertId']!,
        donorUid: state.pathParameters['donorUid']!,
      ),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          HomeShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) => const DashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.emergencies,
              builder: (context, state) => const EmergencyScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.pharmacies,
              builder: (context, state) => PharmacyListScreen(
                medicines: (state.uri.queryParameters['medicines'] ?? '')
                    .split('|')
                    .map((medicine) => medicine.trim())
                    .where((medicine) => medicine.isNotEmpty)
                    .toList(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
