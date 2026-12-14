import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/donor_eligibility_constants.dart';

class DonorProfile {
  const DonorProfile({
    required this.bloodGroup,
    required this.available,
    this.lastDonationAt,
  });

  final String bloodGroup;
  final bool available;
  final DateTime? lastDonationAt;

  /// Jours restants avant de pouvoir redonner (0 si déjà éligible).
  int get daysUntilEligible {
    final last = lastDonationAt;
    if (last == null) return 0;
    final elapsed = DateTime.now().difference(last).inDays;
    final remaining =
        DonorEligibilityConstants.minDaysSinceLastDonation - elapsed;
    return remaining > 0 ? remaining : 0;
  }

  String get eligibilityLabel {
    if (!available) return 'Indisponible';
    final days = daysUntilEligible;
    if (days == 0) return 'Éligible maintenant';
    return 'Éligible dans $days jour${days > 1 ? 's' : ''}';
  }

  String get lastDonationLabel {
    if (lastDonationAt == null) return 'Aucun don enregistré';
    return '${lastDonationAt!.day}/${lastDonationAt!.month}/${lastDonationAt!.year}';
  }

  factory DonorProfile.fromFirestore(Map<String, dynamic> data) {
    DateTime? lastDonation;
    final last = data['lastDonationAt'];
    if (last is Timestamp) {
      lastDonation = last.toDate();
    }
    return DonorProfile(
      bloodGroup: data['bloodGroup'] as String? ?? 'O+',
      available: data['available'] as bool? ?? true,
      lastDonationAt: lastDonation,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'bloodGroup': bloodGroup,
      'available': available,
      'lastDonationAt': lastDonationAt != null
          ? Timestamp.fromDate(lastDonationAt!)
          : null,
    };
  }
}
