import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../providers/blood_alert_notification_watcher.dart';
import '../providers/push_registration_provider.dart';

/// Coquille de navigation principale (Accueil / Urgences / Pharmacies /
/// Profil). Le bouton retour d'Android ramène d'abord à l'Accueil, et ne
/// quitte l'app que depuis l'Accueil.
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
    final index = navigationShell.currentIndex;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) navigationShell.goBranch(0);
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: palette.border.withValues(alpha: 0.6)),
            ),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: palette.surface,
              surfaceTintColor: Colors.transparent,
              indicatorColor: AppColors.primary.withValues(alpha: 0.12),
              height: 70,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  fontSize: 12,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: states.contains(WidgetState.selected)
                      ? AppColors.primary
                      : palette.navInactive,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  size: 24,
                  color: states.contains(WidgetState.selected)
                      ? AppColors.primary
                      : palette.navInactive,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) =>
                  navigationShell.goBranch(i, initialLocation: i == index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.water_drop_outlined),
                  selectedIcon: Icon(Icons.water_drop_rounded),
                  label: 'Urgences',
                ),
                NavigationDestination(
                  icon: Icon(Icons.local_pharmacy_outlined),
                  selectedIcon: Icon(Icons.local_pharmacy_rounded),
                  label: 'Pharmacies',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
