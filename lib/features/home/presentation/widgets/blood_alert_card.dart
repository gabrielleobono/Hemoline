import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/trip.dart';
import '../../../blood_requests/presentation/providers/hospital_provider.dart';
import '../../../pharmacy/presentation/providers/pharmacy_provider.dart';
import '../../data/models/blood_alert.dart';

class BloodAlertCard extends ConsumerWidget {
  const BloodAlertCard({super.key, required this.alert, required this.onTap});
  final BloodAlert alert;
  final VoidCallback onTap;

  bool get _isVerified => alert.alertBadgeVariant == 'verified';
  bool get _isClosed => alert.status != 'open';

  String _metaLine(double? calculatedKm, String? hospitalCity) {
    final km = calculatedKm ?? (alert.distanceKm > 0 ? alert.distanceKm : null);
    final place = km != null
        ? Trip.distance(km)
        : (alert.district.isNotEmpty ? alert.district : (hospitalCity ?? ''));
    return [if (place.isNotEmpty) place, alert.relativeCreatedAt].join('  ·  ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;

    final userPos = ref.watch(userPositionProvider).asData?.value;
    final hospital = ref
        .watch(hospitalProvider(alert.hospitalId))
        .asData
        ?.value;

    // Fiche de l'hôpital si référencé, sinon la position portée par
    // l'alerte (hôpital saisi à la main).
    final distanceKm =
        Trip.km(userPos, hospital?.location) ??
        Trip.km(userPos, alert.location);

    final hospitalName = (hospital != null && hospital.name.isNotEmpty)
        ? hospital.name
        : (alert.hospitalName.isNotEmpty ? alert.hospitalName : 'Hôpital');

    final tone = _isClosed
        ? palette.textSecondary
        : switch (alert.criticality) {
            'critical' => const Color(0xFFDC2626),
            'high' => const Color(0xFFEA580C),
            _ => const Color(0xFFE11D48),
          };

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
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    alert.recipientBloodGroup,
                    style: TextStyle(
                      color: tone,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              hospitalName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          if (_isVerified) ...[
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: AppColors.tealPrimary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isClosed
                            ? 'Clôturée'
                            : _metaLine(distanceKm, hospital?.city),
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
