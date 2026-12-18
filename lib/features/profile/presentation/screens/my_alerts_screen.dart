import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../home/presentation/providers/blood_alert_provider.dart';
import '../../../home/presentation/widgets/blood_alert_card.dart';

/// "Mes alertes" : les alertes de sang publiées par l'utilisateur, ouvertes
/// d'abord, depuis le Profil.
class MyAlertsScreen extends ConsumerWidget {
  const MyAlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(myAlertsProvider);
    final alerts = alertsAsync.asData?.value;
    final open = alerts?.where((a) => a.status == 'open').length ?? 0;

    return HemoPage(
      title: 'Mes alertes',
      subtitle: alerts == null || alerts.isEmpty
          ? null
          : open > 0
          ? '$open en cours · ${alerts.length} au total'
          : '${alerts.length} au total',
      body: alertsAsync.when(
        data: (alerts) {
          if (alerts.isEmpty) {
            return HemoEmpty(
              icon: Icons.campaign_outlined,
              title: 'Aucune alerte',
              message: 'Besoin de sang pour un proche ? Lancez une alerte.',
              action: HemoButton(
                label: 'Nouvelle alerte',
                icon: Icons.add_rounded,
                onPressed: () => context.push(AppRoutes.createEmergency),
              ),
            );
          }
          final sorted = [
            ...alerts.where((a) => a.status == 'open'),
            ...alerts.where((a) => a.status != 'open'),
          ];
          return ListView.builder(
            // Les cartes ont déjà 20 px de marge : 4 de plus alignent leur
            // bord sur le titre.
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 32),
            itemCount: sorted.length,
            itemBuilder: (context, index) {
              final alert = sorted[index];
              return BloodAlertCard(
                alert: alert,
                onTap: () => context.push(AppRoutes.emergencyDetail(alert.id)),
              );
            },
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (_, _) => const HemoEmpty(
          icon: Icons.wifi_off_rounded,
          title: 'Pas de connexion',
          message: 'Vos alertes s’afficheront dès le retour du réseau.',
        ),
      ),
    );
  }
}
