import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/trip.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../home/data/models/blood_alert.dart';
import '../../../home/presentation/providers/blood_alert_provider.dart';
import '../../../pharmacy/presentation/providers/pharmacy_provider.dart';
import '../../data/models/donor_response.dart';
import '../providers/donation_providers.dart';
import '../providers/hospital_provider.dart';
import '../widgets/confirm_donation_sheet.dart';
import '../widgets/report_alert_sheet.dart';

/// Écran "Détails de l'urgence" ouvert depuis une carte d'alerte : le groupe
/// recherché en grand, l'hôpital, et une seule action principale en bas.
class EmergencyDetailScreen extends ConsumerWidget {
  const EmergencyDetailScreen({super.key, required this.alertId});

  final String alertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final alertAsync = ref.watch(bloodAlertByIdProvider(alertId));

    Widget message(String text) => Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(backgroundColor: palette.background, elevation: 0),
      body: Center(
        child: Text(
          text,
          style: TextStyle(fontSize: 16, color: palette.textSecondary),
        ),
      ),
    );

    return alertAsync.when(
      data: (alert) => alert == null
          ? message('Cette alerte n’existe plus.')
          : _EmergencyDetailBody(alert: alert),
      loading: () => Scaffold(
        backgroundColor: palette.background,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (error, stack) => message('Impossible de charger l’alerte.'),
    );
  }
}

class _EmergencyDetailBody extends ConsumerWidget {
  const _EmergencyDetailBody({required this.alert});

  final BloodAlert alert;

  void _share() {
    final text =
        '🚨 URGENCE SANG - NkulSanté 🚨\n\n'
        'Besoin urgent de ${alert.units} poche(s) de sang groupe [${alert.recipientBloodGroup}] !\n'
        '🏥 Établissement : ${alert.hospitalName}\n'
        '📍 Quartier / Ville : ${alert.district}\n'
        '🏢 Service : ${alert.serviceInfo}\n'
        '🏷️ Code Alerte : #${alert.shortCode}\n\n'
        'Si vous êtes du groupe ${alert.recipientBloodGroup} ou compatible, votre don peut sauver une vie dès maintenant !\n'
        '📲 Ouvrez l\'application NkulSanté pour vous engager ou rendez-vous directement à l\'accueil des urgences.';

    // ignore: deprecated_member_use
    Share.share(
      text,
      subject:
          'Urgence Sang ${alert.recipientBloodGroup} - ${alert.hospitalName}',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final hospitalAsync = ref.watch(hospitalProvider(alert.hospitalId));
    final hospital = hospitalAsync.value;
    final currentUserId = ref.watch(currentUserIdProvider).asData?.value;
    final isOwner =
        alert.createdBy.isNotEmpty && currentUserId == alert.createdBy;
    final isOpen = alert.status == 'open';
    final units = alert.units;
    // Un hôpital saisi à la main n'a pas de fiche : on se rabat sur le
    // numéro et la position enregistrés avec l'alerte.
    final phone = alert.contactPhone.isNotEmpty
        ? alert.contactPhone
        : (hospital?.phone ?? '');
    final hasHospitalPlace =
        hospital != null &&
        (hospital.location.latitude != 0 || hospital.location.longitude != 0);
    final place = hasHospitalPlace ? hospital.location : alert.location;
    final km = Trip.km(ref.watch(userPositionProvider).asData?.value, place);
    // Mon engagement (donneur) : « Je viens donner » déjà confirmé ?
    final mine = isOwner || currentUserId == null
        ? null
        : ref.watch(myResponseProvider(alert.id)).asData?.value;
    final engaged = mine != null && !mine.isCancelled;

    return Scaffold(
      backgroundColor: palette.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Hero(
            bloodGroup: alert.recipientBloodGroup,
            caption:
                '$units poche${units > 1 ? 's' : ''} · ${alert.relativeCreatedAt}',
            isOpen: isOpen,
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
            onShare: _share,
            onReport: isOwner
                ? null
                : () =>
                      showReportAlertSheet(context: context, alertId: alert.id),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isOwner) ...[
                  _DonorsPanel(alert: alert, me: currentUserId),
                  const SizedBox(height: 32),
                ],
                if (engaged) ...[
                  _MyDonationCard(
                    response: mine,
                    alertOpen: isOpen,
                    onChat: () => context.push(
                      AppRoutes.alertChat(alert.id, mine.donorUid),
                    ),
                    onCancel: () => _cancelVenue(context, ref, mine),
                  ),
                  const SizedBox(height: 28),
                ],
                Text(
                  alert.hospitalName,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    alert.serviceInfo,
                    hospital?.address ?? alert.district,
                    if (km != null) Trip.distance(km),
                    if (alert.hospitalCustom) 'lieu non vérifié',
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.call_rounded,
                        label: 'Appeler',
                        onTap: phone.isEmpty
                            ? null
                            : () => LauncherService.callPhone(phone),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.directions_rounded,
                        label: 'Itinéraire',
                        onTap: place == null
                            ? null
                            : () => LauncherService.openMapsDirections(
                                latitude: place.latitude,
                                longitude: place.longitude,
                              ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                Text(
                  'Pour donner',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(
                      child: _Requirement(
                        icon: Icons.cake_outlined,
                        label: '18 – 60 ans',
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _Requirement(
                        icon: Icons.monitor_weight_outlined,
                        label: '50 kg min.',
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _Requirement(
                        icon: Icons.restaurant_outlined,
                        label: 'Pas à jeun',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.confirmation_number_outlined,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Code à l’accueil',
                          style: TextStyle(
                            fontSize: 15,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        '#${alert.shortCode}',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: !isOpen
              ? _ClosedBanner()
              : engaged
              ? Row(
                  children: [
                    Expanded(
                      child: HemoOutlineButton(
                        label: 'Itinéraire',
                        icon: Icons.directions_rounded,
                        onPressed: place == null
                            ? null
                            : () => LauncherService.openMapsDirections(
                                latitude: place.latitude,
                                longitude: place.longitude,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HemoOutlineButton(
                        label: 'Écrire',
                        icon: Icons.chat_bubble_outline_rounded,
                        badge: mine.hasUnreadFor(mine.donorUid),
                        onPressed: () => context.push(
                          AppRoutes.alertChat(alert.id, mine.donorUid),
                        ),
                      ),
                    ),
                  ],
                )
              : isOwner
              ? SizedBox(
                  height: 58,
                  child: OutlinedButton.icon(
                    onPressed: () => _confirmCloseAlert(context, ref),
                    icon: const Icon(Icons.task_alt_rounded),
                    label: const Text('Besoin couvert'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                )
              : SizedBox(
                  height: 58,
                  child: FilledButton.icon(
                    onPressed: () => showConfirmDonationSheet(
                      context: context,
                      alert: alert,
                      hospital: hospital,
                    ),
                    icon: const Icon(Icons.volunteer_activism_rounded),
                    label: const Text('Je viens donner'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// Le donneur ne peut plus venir : l'auteur de l'alerte en est informé par
  /// un message (et donc une notification).
  Future<void> _cancelVenue(
    BuildContext context,
    WidgetRef ref,
    DonorResponse mine,
  ) async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text(
          'Vous ne pouvez plus venir ?',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: Text(
          'L’auteur de l’alerte sera prévenu.',
          style: TextStyle(color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Je ne viens plus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final repository = ref.read(donationRepositoryProvider);
    try {
      await repository.setStatus(
        alert.id,
        mine.donorUid,
        DonorResponse.cancelled,
      );
      repository.send(
        alertId: alert.id,
        donorUid: mine.donorUid,
        senderId: mine.donorUid,
        text: 'Désolé, je ne pourrai finalement pas venir.',
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pas de connexion. Réessayez.')),
        );
      }
    }
  }

  Future<void> _confirmCloseAlert(BuildContext context, WidgetRef ref) async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text(
          'Clôturer cette alerte ?',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: Text(
          'Elle disparaîtra des urgences en cours.',
          style: TextStyle(color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Clôturer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(bloodAlertRepositoryProvider).closeAlert(alert.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Impossible de clôturer : $e')));
      }
    }
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.bloodGroup,
    required this.caption,
    required this.isOpen,
    required this.onBack,
    required this.onShare,
    required this.onReport,
  });

  final String bloodGroup;
  final String caption;
  final bool isOpen;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    Widget roundIcon(IconData icon, VoidCallback onTap, String tooltip) =>
        IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Icon(icon, color: Colors.white),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.16),
          ),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 36),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isOpen
              ? const [Color(0xFFEF4444), Color(0xFF991B1B)]
              : const [Color(0xFF64748B), Color(0xFF334155)],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              roundIcon(Icons.arrow_back_rounded, onBack, 'Retour'),
              const Spacer(),
              if (onReport != null) ...[
                roundIcon(Icons.flag_outlined, onReport!, 'Signaler'),
                const SizedBox(width: 8),
              ],
              roundIcon(Icons.ios_share_rounded, onShare, 'Partager'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isOpen ? 'Besoin urgent' : 'Clôturée',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          Text(
            bloodGroup,
            style: const TextStyle(
              fontSize: 96,
              height: 1.05,
              fontWeight: FontWeight.w900,
              letterSpacing: -4,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              caption,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: palette.textPrimary),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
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

class _Requirement extends StatelessWidget {
  const _Requirement({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClosedBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_rounded, color: AppColors.success),
          SizedBox(width: 10),
          Text(
            'Besoin couvert',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.success,
            ),
          ),
        ],
      ),
    );
  }
}

/// Côté donneur, une fois « Je viens donner » confirmé.
class _MyDonationCard extends StatelessWidget {
  const _MyDonationCard({
    required this.response,
    required this.alertOpen,
    required this.onChat,
    required this.onCancel,
  });

  final DonorResponse response;
  final bool alertOpen;
  final VoidCallback onChat;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final donated = response.isDonated;
    final color = donated ? AppColors.success : AppColors.primary;
    final title = donated ? 'Merci pour votre don' : 'Vous êtes attendu';
    final subtitle = donated
        ? 'Votre geste a été enregistré.'
        : response.creatorNotified
        ? 'L’auteur de l’alerte a été prévenu.'
        : 'Votre venue est enregistrée.';
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 8, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                donated ? Icons.favorite_rounded : Icons.check_circle_rounded,
                color: color,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!donated && alertOpen)
                TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.textSecondary,
                  ),
                  child: const Text('Je ne peux plus venir'),
                ),
              if (!alertOpen || donated)
                TextButton.icon(
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: const Text('Conversation'),
                  style: TextButton.styleFrom(foregroundColor: color),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pour l'auteur de l'alerte : compteurs et liste des donneurs engagés, mis
/// à jour en direct. Chaque donneur ouvre sa conversation.
class _DonorsPanel extends ConsumerWidget {
  const _DonorsPanel({required this.alert, required this.me});

  final BloodAlert alert;
  final String? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final donors =
        ref.watch(alertDonorsProvider(alert.id)).asData?.value ?? const [];
    final received = donors.where((d) => d.isDonated).length;
    final coming = donors.where((d) => d.isComing).length;
    final units = alert.units;

    Widget stat(int value, String label, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 14, color: palette.textSecondary),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            stat(coming, 'en route', AppColors.warning),
            const SizedBox(width: 12),
            stat(
              received,
              'sur $units reçu${received > 1 ? 's' : ''}',
              AppColors.success,
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (donors.isEmpty)
          Row(
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 20,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Vous serez prévenu dès qu’un donneur s’engage.',
                  style: TextStyle(fontSize: 14, color: palette.textSecondary),
                ),
              ),
            ],
          )
        else
          for (final donor in donors)
            _DonorTile(
              donor: donor,
              me: me,
              onTap: () =>
                  context.push(AppRoutes.alertChat(alert.id, donor.donorUid)),
            ),
      ],
    );
  }
}

class _DonorTile extends StatelessWidget {
  const _DonorTile({
    required this.donor,
    required this.me,
    required this.onTap,
  });

  final DonorResponse donor;
  final String? me;
  final VoidCallback onTap;

  static String _ago(DateTime? at) {
    if (at == null) return '';
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'à l’instant';
    if (d.inHours < 1) return 'il y a ${d.inMinutes} min';
    if (d.inDays < 1) return 'il y a ${d.inHours} h';
    return 'il y a ${d.inDays} j';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final unread = me != null && donor.hasUnreadFor(me!);
    final status = switch (donor.status) {
      DonorResponse.donated => 'Don reçu',
      DonorResponse.cancelled => 'Ne viendra pas',
      _ => 'En route · ${_ago(donor.respondedAt)}',
    };
    final subtitle = donor.hasMessages
        ? '${donor.lastSenderId == me ? 'Vous : ' : ''}${donor.lastMessage}'
        : status;
    final initial = donor.donorName.trim().isEmpty
        ? '?'
        : donor.donorName.trim()[0].toUpperCase();
    final muted = donor.isCancelled;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor:
                      (muted ? palette.textSecondary : AppColors.primary)
                          .withValues(alpha: 0.12),
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: muted ? palette.textSecondary : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        donor.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: muted
                              ? palette.textSecondary
                              : palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: unread
                              ? palette.textPrimary
                              : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (unread)
                  Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  )
                else if (donor.isDonated)
                  const Icon(Icons.task_alt_rounded, color: AppColors.success)
                else
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 20,
                    color: palette.textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
