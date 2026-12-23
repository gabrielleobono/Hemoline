import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/vital_link_logo.dart';
import '../../../auth/presentation/account_gate.dart';
import '../../../onboarding/presentation/app_tour.dart';
import '../../../pharmacy/data/models/pharmacy.dart';
import '../../../pharmacy/presentation/providers/pharmacy_provider.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../profile/presentation/providers/zone_provider.dart';
import '../../../profile/presentation/widgets/zone_picker_sheet.dart';
import '../providers/blood_alert_provider.dart';
import '../widgets/blood_alert_card.dart';

/// Accueil : l'essentiel d'un coup d'œil. Un chiffre (les urgences en cours),
/// trois actions, puis les urgences et pharmacies les plus proches.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _scanColor = Color(0xFF4F46E5);

  Future<void> _createAlert(BuildContext context) async {
    if (await requireAccount(context, AccountReason.createAlert) &&
        context.mounted) {
      context.push(AppRoutes.createEmergency);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final alertsAsync = ref.watch(bloodAlertsProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final GeoZone guestZone = ref.watch(guestZoneProvider);
    final GeoZone zone = ref.watch(activeZoneProvider).value ?? guestZone;
    final fromProfile = ref.watch(zoneFromProfileProvider);

    final onDuty = ref
        .watch(filteredPharmaciesProvider)
        .where((p) => p.isCurrentlyOnDuty)
        .toList();

    final firstName = (profile?.displayName ?? '').trim().split(' ').first;
    final alerts = alertsAsync.asData?.value;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(top: 12, bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  const VitalLinkLogo(size: 36),
                  const Spacer(),
                  _ZonePill(
                    key: AppTour.zoneKey,
                    city: zone.city,
                    onTap: () => fromProfile
                        ? context.push(AppRoutes.editLocation)
                        : showZonePicker(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                firstName.isEmpty ? 'Bonjour' : 'Bonjour, $firstName',
                style: TextStyle(
                  fontSize: 32,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _UrgencyHero(
                key: AppTour.urgenciesKey,
                count: alerts?.length,
                onTap: () => context.go(AppRoutes.emergencies),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _ActionTile(
                      icon: Icons.local_pharmacy_rounded,
                      label: 'Pharmacies',
                      color: AppColors.tealPrimary,
                      onTap: () => context.go(AppRoutes.pharmacies),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionTile(
                      key: AppTour.scanKey,
                      icon: Icons.document_scanner_rounded,
                      label: 'Scanner',
                      color: _scanColor,
                      onTap: () => context.push(AppRoutes.scan),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionTile(
                      key: AppTour.alertKey,
                      icon: Icons.add_alert_rounded,
                      label: 'Alerter',
                      color: AppColors.primary,
                      onTap: () => _createAlert(context),
                    ),
                  ),
                ],
              ),
            ),
            if (alerts != null && alerts.isNotEmpty) ...[
              _SectionHeader(
                title: 'Près de vous',
                onSeeAll: () => context.go(AppRoutes.emergencies),
              ),
              for (final alert in alerts.take(3))
                BloodAlertCard(
                  alert: alert,
                  onTap: () =>
                      context.push(AppRoutes.emergencyDetail(alert.id)),
                ),
            ],
            if (onDuty.isNotEmpty) ...[
              _SectionHeader(
                title: 'De garde',
                onSeeAll: () => context.go(AppRoutes.pharmacies),
              ),
              for (final pharmacy in onDuty.take(2))
                _PharmacyTile(
                  pharmacy: pharmacy,
                  onTap: () => context.go(AppRoutes.pharmacies),
                ),
            ],
            if (!hasAccount && profile == null) ...[
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _JoinCard(
                  onTap: () => requireAccount(context, AccountReason.profile),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ZonePill extends StatelessWidget {
  const _ZonePill({super.key, required this.city, required this.onTap});

  final String city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      shape: StadiumBorder(side: BorderSide(color: palette.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 17,
                color: AppColors.primary,
              ),
              const SizedBox(width: 5),
              Text(
                city,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grande carte rouge : le nombre d'urgences en cours, rien d'autre.
class _UrgencyHero extends StatelessWidget {
  const _UrgencyHero({super.key, required this.count, required this.onTap});

  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final calm = count == 0;
    final colors = calm
        ? const [Color(0xFF15803D), Color(0xFF22A355)]
        : const [Color(0xFFB91C1C), Color(0xFFEF4444)];
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 168,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: colors,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.3),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              bottom: -40,
              child: Icon(
                calm ? Icons.favorite_rounded : Icons.water_drop_rounded,
                size: 170,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _LiveDot(),
                    const SizedBox(width: 8),
                    Text(
                      'En direct',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (calm)
                  const Text(
                    'Tout est calme',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: Colors.white,
                    ),
                  )
                else
                  Text(
                    count?.toString() ?? '–',
                    style: const TextStyle(
                      fontSize: 52,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2,
                      color: Colors.white,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  calm
                      ? 'Aucune urgence près de vous'
                      : (count == 1
                            ? 'urgence de sang près de vous'
                            : 'urgences de sang près de vous'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 14,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 6 + 8 * _c.value,
              height: 6 + 8 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.5 * (1 - _c.value)),
              ),
            ),
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          height: 108,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.border.withValues(alpha: 0.7)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 12, 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: palette.textPrimary,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(
              foregroundColor: palette.textSecondary,
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Tout voir'),
          ),
        ],
      ),
    );
  }
}

class _PharmacyTile extends StatelessWidget {
  const _PharmacyTile({required this.pharmacy, required this.onTap});

  final Pharmacy pharmacy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final meters = pharmacy.distanceInMeters;
    final distance = meters == null
        ? null
        : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
    final place = pharmacy.neighborhood.isNotEmpty
        ? pharmacy.neighborhood
        : pharmacy.address;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.tealPrimary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.local_pharmacy_rounded,
                    color: AppColors.tealPrimary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pharmacy.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [?distance, if (place.isNotEmpty) place].join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textSecondary.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Invitation discrète à créer un compte, en bas de l'accueil.
class _JoinCard extends StatelessWidget {
  const _JoinCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: AppColors.primary.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const Icon(
                Icons.volunteer_activism_rounded,
                color: AppColors.primary,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Devenez donneur',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
