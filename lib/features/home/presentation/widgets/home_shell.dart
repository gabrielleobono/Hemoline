import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../providers/blood_alert_notification_watcher.dart';
import '../providers/push_registration_provider.dart';

/// Coquille de navigation principale (Accueil / Urgences / Pharmacies /
/// Profil), reprise de la bottom nav des maquettes Figma : icône simple
/// quand l'onglet est inactif, badge rouge arrondi (squircle) autour de
/// l'icône blanche quand il est actif.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Garde le watcher de notifications d'alertes sang vivant tant que
    // l'utilisateur reste dans l'app connectée (quel que soit l'onglet).
    ref.watch(bloodAlertNotificationWatcherProvider);
    // Inscrit l'appareil aux push FCM une fois le profil disponible.
    ref.watch(pushRegistrationProvider);
    final palette = context.palette;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(top: BorderSide(color: palette.border)),
        ),
        child: BottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
          type: BottomNavigationBarType.fixed,
          backgroundColor: palette.surface,
          elevation: 0,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: palette.navInactive,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: _NavChipIcon(icon: Icons.home_rounded),
              label: 'Accueil',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bolt_outlined),
              activeIcon: _NavChipIcon(icon: Icons.bolt_rounded),
              label: 'Urgences',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.local_pharmacy_outlined),
              activeIcon: _NavChipIcon(icon: Icons.local_pharmacy_rounded),
              label: 'Pharmacies',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: _NavChipIcon(icon: Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge rouge arrondi (squircle) affiché derrière l'icône de l'onglet actif.
class _NavChipIcon extends StatelessWidget {
  const _NavChipIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }
}
