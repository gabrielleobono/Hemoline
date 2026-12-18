import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/trip.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../auth/presentation/account_gate.dart';
import '../../../home/data/models/blood_alert.dart';
import '../../../pharmacy/presentation/providers/pharmacy_provider.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/models/hospital.dart';
import '../../data/repositories/donation_repository.dart';
import '../providers/donation_providers.dart';

/// « Je viens donner » : le donneur confirme qu'il part réellement donner,
/// puis voit que l'auteur de l'alerte a été prévenu.
Future<void> showConfirmDonationSheet({
  required BuildContext context,
  required BloodAlert alert,
  required Hospital? hospital,
}) async {
  // Le compte n'est demandé qu'ici, au moment de s'engager.
  if (!await requireAccount(context, AccountReason.donate)) return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) =>
        ConfirmDonationSheet(alert: alert, hospital: hospital),
  );
}

class ConfirmDonationSheet extends ConsumerStatefulWidget {
  const ConfirmDonationSheet({super.key, required this.alert, this.hospital});

  final BloodAlert alert;
  final Hospital? hospital;

  @override
  ConsumerState<ConfirmDonationSheet> createState() =>
      _ConfirmDonationSheetState();
}

class _ConfirmDonationSheetState extends ConsumerState<ConfirmDonationSheet> {
  bool _submitting = false;
  String? _error;

  /// Renseigné une fois l'engagement enregistré : affiche l'écran « C'est
  /// noté ».
  CreatorNotice? _notice;

  BloodAlert get _alert => widget.alert;

  /// Fiche de l'hôpital si référencé, sinon la position portée par l'alerte
  /// (hôpital saisi à la main).
  GeoPoint? get _place {
    final fromHospital = widget.hospital?.location;
    if (fromHospital != null &&
        (fromHospital.latitude != 0 || fromHospital.longitude != 0)) {
      return fromHospital;
    }
    return _alert.location;
  }

  /// Raison qui empêche de s'engager, ou `null`.
  String? _blocker() {
    final donor = ref.watch(donorProfileProvider).asData?.value;
    if (donor == null) return null;
    final days = donor.daysUntilEligible;
    if (days > 0) {
      return 'Votre dernier don est trop récent : vous pourrez redonner '
          'dans $days jour${days > 1 ? 's' : ''}.';
    }
    final group = donor.bloodGroup;
    if (group.isNotEmpty &&
        _alert.compatibleGroups.isNotEmpty &&
        !_alert.compatibleGroups.contains(group)) {
      return 'Votre groupe $group ne convient pas pour cette alerte '
          '(${_alert.compatibleGroups.join(', ')}).';
    }
    return null;
  }

  Future<void> _confirm() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final profile = ref.read(userProfileProvider).asData?.value;
      final donor = ref.read(donorProfileProvider).asData?.value;
      final fullName = profile?.displayName ?? user.displayName ?? '';
      final notice = await ref
          .read(donationRepositoryProvider)
          .commit(
            alertId: _alert.id,
            donorUid: user.uid,
            // Prénom seulement : l'auteur de l'alerte est un inconnu.
            donorName: fullName.trim().split(RegExp(r'\s+')).first,
            donorBloodGroup: donor?.bloodGroup ?? '',
          );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _notice = notice);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible d’enregistrer votre venue.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _openChat() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(AppRoutes.alertChat(_alert.id, uid));
  }

  void _openDirections() {
    final place = _place;
    if (place == null) return;
    LauncherService.openMapsDirections(
      latitude: place.latitude,
      longitude: place.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final position = ref.watch(userPositionProvider).asData?.value;
    final km = Trip.km(position, _place);

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: _notice == null
                  ? _ConfirmView(
                      key: const ValueKey('confirm'),
                      alert: _alert,
                      trip: km == null ? null : Trip.label(km),
                      blocker: _blocker(),
                      error: _error,
                      submitting: _submitting,
                      onConfirm: _confirm,
                    )
                  : _DoneView(
                      key: const ValueKey('done'),
                      alert: _alert,
                      notice: _notice!,
                      onDirections: _place == null ? null : _openDirections,
                      onChat: _openChat,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: context.palette.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _ConfirmView extends StatelessWidget {
  const _ConfirmView({
    super.key,
    required this.alert,
    required this.trip,
    required this.blocker,
    required this.error,
    required this.submitting,
    required this.onConfirm,
  });

  final BloodAlert alert;
  final String? trip;
  final String? blocker;
  final String? error;
  final bool submitting;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Handle(),
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.volunteer_activism_rounded,
            color: AppColors.primary,
            size: 36,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Vous partez donner ?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Quelqu’un compte sur vous. L’auteur de l’alerte sera prévenu '
          'de votre venue.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  alert.recipientBloodGroup,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.hospitalName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trip ??
                          [
                            alert.serviceInfo,
                            alert.district,
                          ].where((s) => s.isNotEmpty).join(' · '),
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
        ),
        if (blocker != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.warning,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    blocker!,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        if (error != null) HemoError(error!),
        HemoButton(
          label: 'Oui, je pars donner',
          loading: submitting,
          onPressed: blocker == null ? onConfirm : null,
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: submitting ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: palette.textSecondary,
            minimumSize: const Size.fromHeight(48),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Pas maintenant'),
        ),
      ],
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({
    super.key,
    required this.alert,
    required this.notice,
    required this.onDirections,
    required this.onChat,
  });

  final BloodAlert alert;
  final CreatorNotice notice;
  final VoidCallback? onDirections;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (icon, status) = switch (notice) {
      CreatorNotice.notified => (
        Icons.notifications_active_rounded,
        'L’auteur de l’alerte vient d’être prévenu',
      ),
      CreatorNotice.inApp => (
        Icons.visibility_rounded,
        'Votre venue s’affiche sur son alerte',
      ),
      CreatorNotice.queued => (
        Icons.cloud_upload_outlined,
        'Il sera prévenu dès le retour du réseau',
      ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Handle(),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 650),
          curve: Curves.elasticOut,
          builder: (context, t, child) =>
              Transform.scale(scale: t, child: child),
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: 0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 48,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'C’est noté, merci !',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.success),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  status,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text.rich(
          TextSpan(
            text: 'À l’accueil, donnez le code ',
            children: [
              TextSpan(
                text: '#${alert.shortCode}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: palette.textSecondary),
        ),
        const SizedBox(height: 28),
        if (onDirections != null) ...[
          HemoButton(
            label: 'Itinéraire',
            icon: Icons.directions_rounded,
            onPressed: onDirections,
          ),
          const SizedBox(height: 12),
        ],
        HemoOutlineButton(
          label: 'Écrire à l’auteur',
          icon: Icons.chat_bubble_outline_rounded,
          onPressed: onChat,
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: palette.textSecondary,
            minimumSize: const Size.fromHeight(48),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}
