import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../auth/presentation/account_gate.dart';
import '../../../home/presentation/providers/blood_alert_provider.dart';
import '../../../home/presentation/widgets/blood_alert_card.dart';

/// Écran « Urgences » : les demandes de sang ouvertes de la zone.
class EmergencyScreen extends ConsumerWidget {
  const EmergencyScreen({super.key});

  Future<void> _createAlert(BuildContext context) async {
    if (await requireAccount(context, AccountReason.createAlert) &&
        context.mounted) {
      context.push(AppRoutes.createEmergency);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(bloodAlertsProvider);
    final palette = context.palette;
    final count = alertsAsync.asData?.value.length;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Urgences',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (count != null && count > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '$count en cours près de vous',
                        style: TextStyle(
                          fontSize: 15,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            ...alertsAsync.when(
              data: (alerts) => alerts.isEmpty
                  ? [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(palette: palette),
                      ),
                    ]
                  : [
                      SliverList.builder(
                        itemCount: alerts.length,
                        itemBuilder: (context, index) => BloodAlertCard(
                          alert: alerts[index],
                          onTap: () => context.push(
                            AppRoutes.emergencyDetail(alerts[index].id),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
              ],
              error: (_, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'Impossible de charger les alertes.',
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createAlert(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Alerter',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 40, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.favorite_rounded,
              size: 40,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Tout est calme',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Aucune demande de sang près de vous.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}
