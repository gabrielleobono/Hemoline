import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/api/nkulsante_api.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/theme_mode_provider.dart';
import '../../../../core/utils/blood_compatibility.dart';
import '../../../auth/data/staff_application_repository.dart';
import '../../../auth/presentation/account_gate.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/models/donor_profile.dart';
import '../../domain/entities/user_profile.dart';
import '../providers/profile_providers.dart';

/// Écran "Mon Profil" : identité, bascule "Prêt à donner", raccourcis et thème,
/// alimenté en temps réel par Firestore (`users/{uid}`, `donors/{uid}`).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$feature bientôt disponible.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final userAsync = ref.watch(userProfileProvider);
    final staffApplicationAsync = ref.watch(staffApplicationProvider);
    final donorAsync = ref.watch(donorProfileProvider);
    final alertsCountAsync = ref.watch(myAlertsCountProvider);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: userAsync.when(
          data: (user) => user == null
              ? _NoProfilePrompt(
                  onCreateProfile: () =>
                      requireAccount(context, AccountReason.profile),
                )
              : _ProfileBody(
                  user: user,
                  staffApplication: staffApplicationAsync.value,
                  donor: donorAsync.value,
                  alertsCount: alertsCountAsync.value ?? 0,
                  onComingSoon: (feature) => _showComingSoon(context, feature),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Erreur de chargement du profil : $error',
                style: TextStyle(color: palette.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({
    required this.user,
    required this.staffApplication,
    required this.donor,
    required this.alertsCount,
    required this.onComingSoon,
  });

  final UserProfile? user;
  final StaffApplication? staffApplication;
  final DonorProfile? donor;
  final int alertsCount;
  final void Function(String feature) onComingSoon;

  Future<void> _openLegal(BuildContext context) async {
    final path = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.palette.background,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'NkulSanté',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Le sang qu’il faut, au bon moment.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: palette.textSecondary),
                ),
                const SizedBox(height: 24),
                _Group(
                  children: [
                    _Row(
                      icon: Icons.description_outlined,
                      label: 'Conditions d’utilisation',
                      onTap: () => Navigator.of(sheetContext).pop('conditions'),
                    ),
                    _Row(
                      icon: Icons.privacy_tip_outlined,
                      label: 'Confidentialité',
                      onTap: () =>
                          Navigator.of(sheetContext).pop('confidentialite'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (path == null || !context.mounted) return;
    final url = NkulSanteApi.sitePage(path);
    if (url.isEmpty || !await LauncherService.openWebPage(url)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la page.')),
      );
    }
  }

  Future<void> _recordDonation(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      helpText: 'Date de votre dernier don',
    );
    if (picked == null) return;
    try {
      await ref
          .read(donorAvailabilityControllerProvider)
          .setLastDonation(picked);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'enregistrer la date.")),
      );
    }
  }

  Future<void> _editBloodGroup(BuildContext context, WidgetRef ref) async {
    final current = BloodCompatibility.fromLabel(donor?.bloodGroup ?? '');
    final selected = await showModalBottomSheet<BloodGroup>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.palette.background,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mon groupe',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.15,
                  children: [
                    for (final group in BloodGroup.values)
                      Material(
                        color: group == current
                            ? AppColors.primary
                            : palette.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: group == current
                                ? AppColors.primary
                                : palette.border,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(sheetContext).pop(group),
                          child: Center(
                            child: Text(
                              group.label,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: group == current
                                    ? Colors.white
                                    : palette.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || !context.mounted) return;
    try {
      await ref
          .read(donorAvailabilityControllerProvider)
          .setBloodGroup(selected.label);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de mettre à jour le groupe.')),
      );
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: const Text(
          'Cette action est irréversible. Votre compte de connexion sera '
          'supprimé définitivement. La suppression des données applicatives '
          'associées est traitée séparément avec le serveur.\n\n'
          'Google peut vous demander de confirmer votre compte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final deleted = await ref.read(authControllerProvider).deleteAccount();
      if (!deleted) return; // reconnexion Google annulée : rien n'est supprimé
      resetSession();
      if (context.mounted) context.go(AppRoutes.home);
    } on FirebaseAuthException catch (error) {
      if (!context.mounted) return;
      final message = switch (error.code) {
        'user-mismatch' =>
          'Choisissez le compte Google avec lequel vous êtes connecté.',
        'requires-recent-login' =>
          'Pour votre sécurité, déconnectez-vous puis reconnectez-vous avant '
              'de supprimer votre compte.',
        _ => 'La suppression du compte a échoué. Réessayez.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La suppression du compte a échoué.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isAvailable = donor?.available ?? false;
    final donationsCount = donor?.lastDonationAt != null ? 1 : 0;
    final bloodGroup = donor != null && donor!.bloodGroup.isNotEmpty
        ? donor!.bloodGroup
        : null;

    final themeMode = ref.watch(themeModeProvider);
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    void setAvailable(bool value) => ref
        .read(donorAvailabilityControllerProvider)
        .setAvailable(value)
        .catchError((_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pas de connexion. Réessayez.')),
          );
        });

    final location = [
      user?.city,
      user?.country,
    ].where((s) => s != null && s.isNotEmpty).join(', ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: [
        Row(
          children: [
            Text(
              'Profil',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: palette.textPrimary,
              ),
            ),
            const Spacer(),
            IconButton.filledTonal(
              tooltip: isDark ? 'Mode clair' : 'Mode sombre',
              style: IconButton.styleFrom(backgroundColor: palette.surface),
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: palette.textPrimary,
              ),
              onPressed: () => ref
                  .read(themeModeProvider.notifier)
                  .setMode(isDark ? ThemeMode.light : ThemeMode.dark),
            ),
          ],
        ),
        const SizedBox(height: 24),
        // Identité
        Row(
          children: [
            _Avatar(name: user?.displayName ?? ''),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user?.displayName ?? 'Utilisateur NkulSanté',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      if (user?.verified ?? false) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.verified_rounded,
                          size: 20,
                          color: AppColors.info,
                        ),
                      ],
                    ],
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: TextStyle(
                        fontSize: 15,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        // Carte donneur : groupe sanguin + disponibilité, en un coup d'œil.
        _DonorCard(
          bloodGroup: bloodGroup,
          available: isAvailable,
          status: isAvailable
              ? (donor?.eligibilityLabel ?? 'Éligible maintenant')
              : 'Alertes en pause',
          onEditGroup: () => _editBloodGroup(context, ref),
          onToggle: setAvailable,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _Stat(
                value: '$donationsCount',
                label: 'Dons',
                icon: Icons.favorite_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Stat(
                value: '$alertsCount',
                label: 'Alertes',
                icon: Icons.campaign_rounded,
              ),
            ),
          ],
        ),
        if (staffApplication != null) ...[
          const SizedBox(height: 16),
          _StaffStatus(status: staffApplication!.status),
        ],
        const SizedBox(height: 28),
        _Group(
          children: [
            _Row(
              icon: Icons.campaign_outlined,
              label: 'Mes alertes',
              badge: alertsCount > 0 ? '$alertsCount' : null,
              onTap: () => context.push(AppRoutes.myAlerts),
            ),
            if (donor != null)
              _Row(
                icon: Icons.water_drop_outlined,
                label: 'J’ai donné du sang',
                onTap: () => _recordDonation(context, ref),
              ),
            _Row(
              icon: Icons.menu_book_outlined,
              label: 'Guide du donneur',
              onTap: () => context.push(AppRoutes.donorGuide),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _Group(
          children: [
            _Row(
              icon: Icons.location_on_outlined,
              label: 'Ma ville',
              value: user?.city,
              onTap: () => context.push(AppRoutes.editLocation),
            ),
            if (staffApplication == null && user?.role == 'citizen')
              _Row(
                icon: Icons.medical_services_outlined,
                label: 'Je suis soignant',
                onTap: () => context.push(AppRoutes.staffApplication),
              ),
            _Row(
              icon: Icons.info_outline_rounded,
              label: 'À propos',
              onTap: () => _openLegal(context),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _Group(
          children: [
            _Row(
              icon: Icons.logout_rounded,
              label: 'Se déconnecter',
              color: AppColors.primary,
              showChevron: false,
              onTap: () async {
                await ref.read(authControllerProvider).signOut();
                resetSession();
                if (context.mounted) context.go(AppRoutes.home);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => _deleteAccount(context, ref),
            style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
            child: const Text('Supprimer mon compte'),
          ),
        ),
      ],
    );
  }
}

class _NoProfilePrompt extends StatelessWidget {
  const _NoProfilePrompt({required this.onCreateProfile});

  final VoidCallback onCreateProfile;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profil',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: palette.textPrimary,
            ),
          ),
          const Spacer(),
          Center(
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.volunteer_activism_rounded,
                size: 52,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'Devenez donneur',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Recevez les alertes de votre groupe sanguin.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: palette.textSecondary,
              ),
            ),
          ),
          const Spacer(flex: 2),
          SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton(
              onPressed: onCreateProfile,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Se connecter'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF87171), AppColors.primaryDark],
        ),
      ),
      child: Text(
        _initials,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _DonorCard extends StatelessWidget {
  const _DonorCard({
    required this.bloodGroup,
    required this.available,
    required this.status,
    required this.onEditGroup,
    required this.onToggle,
  });

  final String? bloodGroup;
  final bool available;
  final String status;
  final VoidCallback onEditGroup;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: available
              ? const [Color(0xFFEF4444), AppColors.primaryDark]
              : const [Color(0xFF64748B), Color(0xFF334155)],
        ),
        boxShadow: [
          BoxShadow(
            color: (available ? AppColors.primary : const Color(0xFF334155))
                .withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 14, 20),
          child: Row(
            children: [
              InkWell(
                onTap: onEditGroup,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: bloodGroup != null
                      ? Text(
                          bloodGroup!,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.add_rounded,
                          size: 34,
                          color: Colors.white,
                        ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bloodGroup != null ? 'Donneur' : 'Mon groupe',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: available,
                onChanged: onToggle,
                activeThumbColor: AppColors.primary,
                activeTrackColor: Colors.white,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.25),
                trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 15, color: palette.textSecondary),
            ),
          ),
          Icon(icon, size: 20, color: AppColors.primary.withValues(alpha: 0.7)),
        ],
      ),
    );
  }
}

class _StaffStatus extends StatelessWidget {
  const _StaffStatus({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (status) {
      'approved' => (
        Icons.verified_rounded,
        'Soignant vérifié',
        AppColors.success,
      ),
      'rejected' => (
        Icons.error_outline_rounded,
        'Dossier soignant à corriger',
        AppColors.primary,
      ),
      _ => (
        Icons.hourglass_top_rounded,
        'Dossier soignant en vérification',
        AppColors.warning,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 58, color: palette.border),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.badge,
    this.color,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? value;
  final String? badge;
  final Color? color;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color ?? palette.textPrimary),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color ?? palette.textPrimary,
                ),
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: TextStyle(fontSize: 15, color: palette.textSecondary),
              ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            if (showChevron) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary.withValues(alpha: 0.6),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
