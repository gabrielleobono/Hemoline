import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/blood_compatibility.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../profile/presentation/providers/zone_provider.dart';
import '../../data/datasources/africa_locations.dart';
import '../../data/staff_application_repository.dart';
import '../providers/auth_providers.dart';

/// "Créer mon profil" : une question par écran, en 4 étapes courtes
/// (identité, groupe sanguin, ville, rôle).
///
/// Affiché juste après la première connexion Google si aucun document
/// `users/{uid}` n'existe — cf. le `redirect` de [appRouter]. La ville est
/// pré-remplie avec celle que le visiteur utilisait déjà en mode invité.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  static const _stepCount = 4;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _facilityController = TextEditingController();
  final _professionController = TextEditingController();
  final _matriculeController = TextEditingController();

  int _step = 0;
  bool _forward = true;
  late String _country;
  late String _city;
  BloodGroup? _bloodGroup;
  bool _bloodGroupUnknown = false;
  bool _cityChosen = false;
  bool _readyToDonate = true;
  bool _isMedicalStaff = false;
  File? _staffDocument;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final zone = ref.read(guestZoneProvider);
    _country = zone.country;
    _city = zone.city;
    // Nom du compte Google, modifiable : évite une saisie au premier lancement.
    final googleName = ref
        .read(authRepositoryProvider)
        .currentUser
        ?.displayName;
    if (googleName != null && googleName.trim().isNotEmpty) {
      _nameController.text = googleName.trim();
    }
    for (final c in [
      _nameController,
      _phoneController,
      _facilityController,
      _professionController,
      _matriculeController,
    ]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _facilityController.dispose();
    _professionController.dispose();
    _matriculeController.dispose();
    super.dispose();
  }

  String get _dialCode => AfricaLocations.dialCodeByCountry[_country] ?? '';

  /// Numéro complet : l'indicatif du pays est ajouté s'il n'a pas été tapé.
  String get _fullPhone {
    final raw = _phoneController.text.trim();
    if (raw.startsWith('+') || raw.startsWith('00')) return raw;
    return '$_dialCode $raw'.trim();
  }

  bool get _phoneValid =>
      _phoneController.text.replaceAll(RegExp(r'\D'), '').length >= 8;

  bool get _canContinue => switch (_step) {
    0 => _nameController.text.trim().isNotEmpty && _phoneValid,
    1 => _bloodGroup != null || _bloodGroupUnknown,
    2 => true,
    _ =>
      !_isMedicalStaff ||
          (_facilityController.text.trim().isNotEmpty &&
              _professionController.text.trim().isNotEmpty &&
              _matriculeController.text.trim().isNotEmpty &&
              _staffDocument != null),
  };

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _forward = step > _step;
      _step = step;
      _errorMessage = null;
    });
  }

  void _next() {
    if (!_canContinue || _isSubmitting) return;
    if (_step < _stepCount - 1) {
      _goTo(_step + 1);
    } else {
      _submit();
    }
  }

  /// Quitter sans créer de profil : on revient en invité, sur l'accueil.
  Future<void> _later() async {
    await ref.read(authControllerProvider).signOut();
    resetSession();
    if (mounted) context.go(AppRoutes.home);
  }

  void _back() {
    if (_isSubmitting) return;
    if (_step > 0) {
      _goTo(_step - 1);
    } else {
      _later();
    }
  }

  Future<void> _pickStaffDocument() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (image != null && mounted) {
      setState(() => _staffDocument = File(image.path));
    }
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(profileCreationControllerProvider)
          .createProfile(
            displayName: name,
            phone: _fullPhone,
            country: _country,
            city: _city,
            region: AfricaLocations.defaultRegionFor(_country, _city),
            isDonor: _readyToDonate,
            bloodGroup: _bloodGroup?.label,
          )
          // La persistance hors-ligne de Firestore écrit déjà dans le cache
          // local immédiatement ; ce Future n'attend que l'accusé du
          // serveur. Sur un réseau faible, on n'attend pas indéfiniment —
          // la synchronisation se termine en arrière-plan.
          .timeout(const Duration(seconds: 6), onTimeout: () {});
      markProfileComplete();
      if (!mounted) return;
      if (_isMedicalStaff) {
        try {
          await StaffApplicationRepository().submit(
            uid: ref.read(authRepositoryProvider).currentUser!.uid,
            fullName: name,
            facilityName: _facilityController.text.trim(),
            profession: _professionController.text.trim(),
            matricule: _matriculeController.text.trim(),
            document: _staffDocument!,
          );
          if (!mounted) return;
          context.go(AppRoutes.home);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profil créé. Votre dossier sera vérifié.'),
            ),
          );
        } catch (_) {
          // Profil créé mais envoi du dossier échoué : on propose de le renvoyer.
          if (!mounted) return;
          context.go(AppRoutes.staffApplication);
        }
        return;
      }
      context.go(AppRoutes.home);
    } catch (e, st) {
      debugPrint(
        "[createProfile] uid=${FirebaseAuth.instance.currentUser?.uid} anon=${FirebaseAuth.instance.currentUser?.isAnonymous} error=$e\n$st",
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Connexion impossible. Réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLast = _step == _stepCount - 1;
    // La position peut arriver après l'ouverture : on suit la ville détectée
    // tant que l'utilisateur n'en a pas choisi une lui-même.
    ref.listen(guestZoneProvider, (_, zone) {
      if (_cityChosen) return;
      setState(() {
        _country = zone.country;
        _city = zone.city;
      });
    });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(
                step: _step,
                stepCount: _stepCount,
                onBack: _back,
                onLater: _later,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final incoming = child.key == ValueKey(_step);
                    final dx = (incoming == _forward) ? 0.12 : -0.12;
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(dx, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _buildStep(context),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Column(
                  children: [
                    if (_errorMessage != null) ...[
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: FilledButton(
                        onPressed: _canContinue && !_isSubmitting
                            ? _next
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          disabledBackgroundColor: palette.border,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isLast ? 'Terminer' : 'Continuer',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context) => switch (_step) {
    0 => _StepLayout(
      title: 'Faisons\nconnaissance',
      subtitle: 'Pour qu’un hôpital puisse vous joindre.',
      children: [
        _BigField(
          controller: _nameController,
          hint: 'Nom complet',
          icon: Icons.person_outline_rounded,
          capitalization: TextCapitalization.words,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 14),
        _BigField(
          controller: _phoneController,
          hint: '6 00 00 00 00',
          icon: Icons.phone_outlined,
          prefix: _dialCode,
          keyboard: TextInputType.phone,
          action: TextInputAction.done,
          onSubmitted: (_) => _next(),
        ),
      ],
    ),
    1 => _StepLayout(
      title: 'Votre groupe\nsanguin',
      subtitle: 'Pour recevoir les alertes compatibles.',
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final group in BloodGroup.values)
              _BloodTile(
                label: group.label,
                selected: _bloodGroup == group,
                onTap: () => setState(() {
                  _bloodGroup = group;
                  _bloodGroupUnknown = false;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _ChoiceCard(
          icon: Icons.help_outline_rounded,
          title: 'Je ne sais pas encore',
          selected: _bloodGroupUnknown,
          onTap: () => setState(() {
            _bloodGroupUnknown = true;
            _bloodGroup = null;
          }),
        ),
      ],
    ),
    2 => _StepLayout(
      title: 'Votre ville',
      subtitle: 'Vous verrez les urgences autour de vous.',
      children: [
        for (final entry in AfricaLocations.citiesByCountry.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              '${AfricaLocations.flagByCountry[entry.key] ?? ''}  ${entry.key}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.palette.textSecondary,
              ),
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final city in entry.value)
                _CityChip(
                  label: city,
                  selected: _country == entry.key && _city == city,
                  onTap: () => setState(() {
                    _country = entry.key;
                    _city = city;
                    _cityChosen = true;
                  }),
                ),
            ],
          ),
        ],
      ],
    ),
    _ => _StepLayout(
      title: 'Vous êtes…',
      subtitle: 'Vous pourrez changer plus tard.',
      children: [
        _ChoiceCard(
          icon: Icons.water_drop_rounded,
          title: 'Donneur',
          caption: 'Je veux aider',
          selected: !_isMedicalStaff,
          onTap: () => setState(() => _isMedicalStaff = false),
        ),
        const SizedBox(height: 12),
        _ChoiceCard(
          icon: Icons.medical_services_rounded,
          title: 'Soignant',
          caption: 'Je travaille dans un hôpital',
          selected: _isMedicalStaff,
          onTap: () => setState(() => _isMedicalStaff = true),
        ),
        const SizedBox(height: 20),
        if (!_isMedicalStaff)
          _SwitchRow(
            title: 'Alertes d’urgence',
            value: _readyToDonate,
            onChanged: (v) => setState(() => _readyToDonate = v),
          )
        else ...[
          _BigField(
            controller: _facilityController,
            hint: 'Établissement',
            icon: Icons.local_hospital_outlined,
            capitalization: TextCapitalization.words,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          _BigField(
            controller: _professionController,
            hint: 'Fonction',
            icon: Icons.badge_outlined,
            capitalization: TextCapitalization.sentences,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          _BigField(
            controller: _matriculeController,
            hint: 'Matricule',
            icon: Icons.numbers_rounded,
            action: TextInputAction.done,
          ),
          const SizedBox(height: 12),
          _ChoiceCard(
            icon: _staffDocument == null
                ? Icons.add_a_photo_outlined
                : Icons.check_circle_rounded,
            title: _staffDocument == null
                ? 'Photo du justificatif'
                : 'Justificatif ajouté',
            caption: 'Vu uniquement par notre équipe',
            selected: _staffDocument != null,
            onTap: _isSubmitting ? null : _pickStaffDocument,
          ),
        ],
      ],
    ),
  };
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.step,
    required this.stepCount,
    required this.onBack,
    required this.onLater,
  });

  final int step;
  final int stepCount;
  final VoidCallback onBack;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: step > 0
                ? IconButton(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: palette.textPrimary,
                  )
                : null,
          ),
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < stepCount; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 5,
                      decoration: BoxDecoration(
                        color: i <= step ? AppColors.primary : palette.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onLater,
            style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
            child: const Text('Plus tard'),
          ),
        ],
      ),
    );
  }
}

class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 34,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: TextStyle(fontSize: 16, color: palette.textSecondary),
        ),
        const SizedBox(height: 32),
        ...children,
      ],
    );
  }
}

class _BigField extends StatelessWidget {
  const _BigField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.prefix,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.action,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final String? prefix;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      textCapitalization: capitalization,
      textInputAction: action,
      onSubmitted: onSubmitted,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontWeight: FontWeight.w500,
          color: palette.textSecondary.withValues(alpha: 0.7),
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: palette.textSecondary),
              if (prefix != null && prefix!.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  prefix!,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 20),
        border: border(palette.border),
        enabledBorder: border(palette.border),
        focusedBorder: border(AppColors.primary, 1.6),
      ),
    );
  }
}

class _BloodTile extends StatelessWidget {
  const _BloodTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : palette.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.caption,
  });

  final IconData icon;
  final String title;
  final String? caption;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? AppColors.primary : palette.border,
          width: selected ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary
                      : palette.border.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: selected ? Colors.white : palette.textSecondary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (caption != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        caption!,
                        style: TextStyle(
                          fontSize: 14,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : palette.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? AppColors.primary : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.notifications_active_outlined,
            color: palette.textSecondary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
