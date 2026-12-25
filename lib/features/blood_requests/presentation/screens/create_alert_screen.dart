import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/blood_compatibility.dart';
import '../../../auth/data/datasources/africa_locations.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/models/hospital.dart';

/// Hôpitaux limités au pays et à la région de l'utilisateur courant — même
/// règle de zone que les alertes et les pharmacies.
final _hospitalsListProvider = FutureProvider<List<Hospital>>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  if (profile == null || profile.country.isEmpty || profile.region.isEmpty) {
    return const [];
  }
  final snapshot = await FirebaseFirestore.instance
      .collection('hospitals')
      .where('country', isEqualTo: profile.country)
      .where('region', isEqualTo: profile.region)
      .get();
  return snapshot.docs
      .map((doc) => Hospital.fromFirestore(doc.id, doc.data()))
      .toList();
});

/// Choix « Mon hôpital n'est pas dans la liste » renvoyé par la liste.
const _otherHospital = Hospital(
  id: '__other__',
  name: '',
  address: '',
  phone: '',
  city: '',
  location: GeoPoint(0, 0),
);

/// "Nouvelle alerte" : tout tient sur un écran — en urgence, la vitesse
/// prime. Groupe, poches, hôpital, puis un seul bouton pour diffuser.
class CreateAlertScreen extends ConsumerStatefulWidget {
  const CreateAlertScreen({super.key});

  @override
  ConsumerState<CreateAlertScreen> createState() => _CreateAlertScreenState();
}

class _CreateAlertScreenState extends ConsumerState<CreateAlertScreen> {
  BloodGroup? _bloodGroup;
  Hospital? _hospital;

  /// L'hôpital a été saisi à la main (absent de `hospitals/`). L'alerte
  /// reste alors citoyenne, même publiée par un soignant vérifié.
  bool _hospitalCustom = false;
  int _unitsNeeded = 1;
  String _criticality = 'high';

  final _departmentController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _departmentController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _bloodGroup != null &&
      _hospital != null &&
      // Sans fiche hôpital, ce numéro est le seul moyen de joindre l'auteur.
      (!_hospitalCustom || _phoneController.text.trim().isNotEmpty) &&
      !_isSubmitting;

  Future<void> _submit() async {
    final bloodGroup = _bloodGroup;
    final hospital = _hospital;
    if (bloodGroup == null || hospital == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _errorMessage = 'Connectez-vous pour publier une alerte.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final profile = ref.read(userProfileProvider).asData?.value;
      final compatible = BloodCompatibility.compatibleDonorsFor(
        bloodGroup,
      ).map((g) => g.label).toList();

      // Le badge vérifié vient uniquement du profil, validé par un
      // administrateur dans le back-office : les règles Firestore refusent
      // toute alerte `medical_staff` d'un compte non vérifié.
      // Un hôpital saisi à la main n'est vérifié par personne : l'alerte
      // reste citoyenne, quel que soit le statut de l'auteur.
      final isVerifiedCaregiver =
          !_hospitalCustom && (profile?.isVerifiedMedicalStaff ?? false);
      final country = profile?.country ?? '';
      final region = _hospitalCustom && hospital.city != profile?.city
          ? AfricaLocations.defaultRegionFor(country, hospital.city)
          : profile?.region ?? '';

      final contactPhone = _phoneController.text.trim().isNotEmpty
          ? _phoneController.text.trim()
          : hospital.phone;

      final doc = await FirebaseFirestore.instance
          .collection('bloodAlerts')
          .add({
            'recipientBloodGroup': bloodGroup.label,
            'compatibleGroups': compatible,
            'units': _unitsNeeded,
            'criticality': _criticality,
            'hospitalId': _hospitalCustom ? '' : hospital.id,
            if (_hospitalCustom) 'hospitalCustom': true,
            'location': hospital.location,
            'createdBy': user.uid,
            'country': country,
            'region': region,
            'status': 'open',
            'createdAt': FieldValue.serverTimestamp(),
            'expiresAt': Timestamp.fromDate(
              DateTime.now().add(const Duration(hours: 24)),
            ),
            'hospitalName': hospital.name,
            'serviceInfo': _departmentController.text.trim().isNotEmpty
                ? _departmentController.text.trim()
                : 'Urgences',
            'contactPhone': contactPhone,
            'district': hospital.city,
            'distanceKm': 0,
            'alertBadgeLabel': isVerifiedCaregiver
                ? 'Alerte médicale vérifiée'
                : 'Alerte citoyenne',
            'alertBadgeVariant': isVerifiedCaregiver ? 'verified' : 'citizen',
            'source': isVerifiedCaregiver ? 'medical_staff' : 'citizen',
            'bloodGroupTagLabel': bloodGroup.label,
            'ctaSubtitleText': '$_unitsNeeded poche(s) · ${hospital.name}',
          });

      if (!mounted) return;
      Navigator.of(context).pop(doc.id);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = error.code == 'permission-denied'
            ? 'Publication refusée. Réessayez plus tard.'
            : 'Échec. Vérifiez votre connexion.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Échec. Vérifiez votre connexion.';
      });
    }
  }

  Future<void> _pickHospital(List<Hospital> hospitals) async {
    FocusScope.of(context).unfocus();
    if (hospitals.isEmpty) return _enterHospital();
    final picked = await showModalBottomSheet<Hospital>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      builder: (sheetContext) => _HospitalSheet(
        hospitals: hospitals,
        selected: _hospitalCustom ? null : _hospital,
      ),
    );
    if (picked == null || !mounted) return;
    if (identical(picked, _otherHospital)) return _enterHospital();
    setState(() {
      // L'ancien numéro venait peut-être d'un autre hôpital.
      final previousPhone = _hospital?.phone ?? '';
      if (_phoneController.text.trim().isEmpty ||
          _phoneController.text.trim() == previousPhone) {
        _phoneController.text = picked.phone;
      }
      _hospital = picked;
      _hospitalCustom = false;
    });
  }

  /// Saisie d'un hôpital absent de la liste : nom, ville, et position.
  Future<void> _enterHospital() async {
    final profile = ref.read(userProfileProvider).asData?.value;
    final country = profile?.country ?? '';
    final cities = AfricaLocations.citiesByCountry[country] ?? const [];
    final entered = await showModalBottomSheet<Hospital>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      builder: (sheetContext) => _CustomHospitalSheet(
        country: country,
        cities: cities,
        initial: _hospitalCustom ? _hospital : null,
        defaultCity: profile?.city ?? '',
      ),
    );
    if (entered == null || !mounted) return;
    setState(() {
      if (!_hospitalCustom &&
          _phoneController.text.trim() == (_hospital?.phone ?? '')) {
        _phoneController.text = profile?.phone ?? '';
      }
      _hospital = entered;
      _hospitalCustom = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hospitalsAsync = ref.watch(_hospitalsListProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: palette.textPrimary),
          tooltip: 'Fermer',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_errorMessage != null) ...[
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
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
                child: FilledButton.icon(
                  onPressed: _canSubmit ? _submit : null,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.campaign_rounded),
                  label: const Text('Diffuser l’alerte'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: palette.border,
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
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text(
            'Nouvelle alerte',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          _BadgeLine(profile: profile, hospitalCustom: _hospitalCustom),
          const SizedBox(height: 28),
          const _Label('Groupe recherché'),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.15,
            children: [
              for (final group in BloodGroup.values)
                _GroupTile(
                  label: group.label,
                  selected: _bloodGroup == group,
                  onTap: _isSubmitting
                      ? null
                      : () => setState(() => _bloodGroup = group),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const _Label('Poches'),
          Row(
            children: [
              _RoundStep(
                icon: Icons.remove_rounded,
                onTap: _isSubmitting || _unitsNeeded <= 1
                    ? null
                    : () => setState(() => _unitsNeeded--),
              ),
              Expanded(
                child: Text(
                  '$_unitsNeeded',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              _RoundStep(
                icon: Icons.add_rounded,
                onTap: _isSubmitting || _unitsNeeded >= 20
                    ? null
                    : () => setState(() => _unitsNeeded++),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const _Label('Urgence'),
          Row(
            children: [
              for (final (value, label, color) in const [
                ('medium', 'Normale', AppColors.info),
                ('high', 'Urgente', AppColors.warning),
                ('critical', 'Vitale', AppColors.primary),
              ]) ...[
                if (value != 'medium') const SizedBox(width: 10),
                Expanded(
                  child: _LevelChip(
                    label: label,
                    color: color,
                    selected: _criticality == value,
                    onTap: _isSubmitting
                        ? null
                        : () => setState(() => _criticality = value),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 28),
          const _Label('Hôpital'),
          hospitalsAsync.when(
            data: (hospitals) => _PickerField(
              icon: Icons.local_hospital_outlined,
              value: _hospital?.name,
              caption: _hospitalCustom
                  ? '${_hospital?.city} · non référencé'
                  : _hospital?.city,
              placeholder: hospitals.isEmpty
                  ? 'Indiquer l’hôpital'
                  : 'Choisir l’hôpital',
              onTap: _isSubmitting ? null : () => _pickHospital(hospitals),
            ),
            loading: () => const _PickerField(
              icon: Icons.local_hospital_outlined,
              placeholder: 'Chargement…',
            ),
            // Liste injoignable : la saisie à la main reste possible.
            error: (_, _) => _PickerField(
              icon: Icons.local_hospital_outlined,
              value: _hospital?.name,
              caption: _hospital?.city,
              placeholder: 'Indiquer l’hôpital',
              onTap: _isSubmitting ? null : _enterHospital,
            ),
          ),
          const SizedBox(height: 12),
          _Field(
            controller: _departmentController,
            hint: 'Service (optionnel)',
            icon: Icons.meeting_room_outlined,
            enabled: !_isSubmitting,
          ),
          const SizedBox(height: 12),
          _Field(
            controller: _phoneController,
            hint: 'Téléphone de contact',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            enabled: !_isSubmitting,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: context.palette.textPrimary,
        ),
      ),
    );
  }
}

/// Une ligne : quel badge portera l'alerte. Le statut « soignant vérifié »
/// est attribué par l'équipe NkulSanté depuis le back-office.
class _BadgeLine extends StatelessWidget {
  const _BadgeLine({required this.profile, required this.hospitalCustom});

  final UserProfile? profile;
  final bool hospitalCustom;

  @override
  Widget build(BuildContext context) {
    final verified =
        !hospitalCustom && (profile?.isVerifiedMedicalStaff ?? false);
    final pending = profile?.isPendingMedicalStaff ?? false;
    final color = verified ? AppColors.success : context.palette.textSecondary;
    return Row(
      children: [
        Icon(
          verified ? Icons.verified_rounded : Icons.shield_outlined,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            verified
                ? 'Alerte vérifiée'
                : pending
                ? 'Alerte citoyenne · vérification en cours'
                : 'Alerte citoyenne',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : palette.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _RoundStep extends StatelessWidget {
  const _RoundStep({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return IconButton.filledTonal(
      onPressed: onTap,
      iconSize: 28,
      style: IconButton.styleFrom(
        minimumSize: const Size(60, 60),
        backgroundColor: palette.surface,
        side: BorderSide(color: palette.border),
      ),
      icon: Icon(icon, color: palette.textPrimary),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? color : palette.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? color : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.placeholder,
    this.value,
    this.caption,
    this.onTap,
  });

  final IconData icon;
  final String placeholder;
  final String? value;
  final String? caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasValue = value != null;
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: hasValue ? AppColors.primary : palette.border,
          width: hasValue ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: hasValue ? AppColors.primary : palette.textSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value ?? placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: hasValue
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: hasValue
                            ? palette.textPrimary
                            : palette.textSecondary,
                      ),
                    ),
                    if (caption != null)
                      Text(
                        caption!,
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.expand_more_rounded, color: palette.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.enabled,
    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool enabled;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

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
      enabled: enabled,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: TextStyle(fontSize: 16, color: palette.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: palette.textSecondary),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Icon(icon, color: palette.textSecondary),
        ),
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: border(palette.border),
        enabledBorder: border(palette.border),
        disabledBorder: border(palette.border),
        focusedBorder: border(AppColors.primary, 1.6),
      ),
    );
  }
}

class _HospitalSheet extends StatefulWidget {
  const _HospitalSheet({required this.hospitals, required this.selected});

  final List<Hospital> hospitals;
  final Hospital? selected;

  @override
  State<_HospitalSheet> createState() => _HospitalSheetState();
}

class _HospitalSheetState extends State<_HospitalSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.hospitals
        : widget.hospitals
              .where(
                (h) =>
                    h.name.toLowerCase().contains(q) ||
                    h.city.toLowerCase().contains(q),
              )
              .toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hôpital',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: palette.textPrimary,
                  ),
                ),
                if (widget.hospitals.length > 6) ...[
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Rechercher',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: palette.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: list.length + 1,
              itemBuilder: (context, i) {
                if (i == list.length) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: palette.border),
                      ),
                      leading: const Icon(
                        Icons.add_location_alt_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Mon hôpital n’est pas dans la liste',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      onTap: () => Navigator.of(context).pop(_otherHospital),
                    ),
                  );
                }
                final h = list[i];
                final isSelected = widget.selected?.id == h.id;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 2,
                  ),
                  title: Text(
                    h.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    h.city,
                    style: TextStyle(color: palette.textSecondary),
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(h),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Hôpital absent de la liste : nom, ville et, si l'on est sur place, la
/// position GPS (sinon le centre de la ville). Renvoie un [Hospital] sans id.
class _CustomHospitalSheet extends StatefulWidget {
  const _CustomHospitalSheet({
    required this.country,
    required this.cities,
    required this.initial,
    required this.defaultCity,
  });

  final String country;
  final List<String> cities;
  final Hospital? initial;
  final String defaultCity;

  @override
  State<_CustomHospitalSheet> createState() => _CustomHospitalSheetState();
}

class _CustomHospitalSheetState extends State<_CustomHospitalSheet> {
  late final _nameController = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late String _city = widget.initial?.city.isNotEmpty == true
      ? widget.initial!.city
      : widget.cities.contains(widget.defaultCity)
      ? widget.defaultCity
      : (widget.cities.isNotEmpty ? widget.cities.first : widget.defaultCity);
  bool _onSite = true;
  bool _locating = false;
  String? _note;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _canConfirm =>
      _nameController.text.trim().length >= 3 && _city.isNotEmpty && !_locating;

  Future<void> _confirm() async {
    GeoPoint? point;
    if (_onSite) {
      setState(() {
        _locating = true;
        _note = null;
      });
      try {
        final position = await LocationService.getCurrentPosition().timeout(
          const Duration(seconds: 10),
        );
        if (position != null) {
          point = GeoPoint(position.latitude, position.longitude);
        }
      } catch (_) {
        // Pas de GPS : centre de la ville ci-dessous.
      }
      if (!mounted) return;
      if (point == null) {
        setState(() {
          _locating = false;
          _onSite = false;
          _note = 'Position indisponible : le centre de $_city sera utilisé.';
        });
        return;
      }
    }
    if (point == null) {
      final c = AfricaLocations.coordinatesByCity[widget.country]?[_city];
      point = c == null ? const GeoPoint(0, 0) : GeoPoint(c.$1, c.$2);
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      Hospital(
        id: '',
        name: _nameController.text.trim(),
        address: '',
        phone: '',
        city: _city,
        location: point,
        country: widget.country,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Votre hôpital',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _Field(
              controller: _nameController,
              hint: 'Nom de l’hôpital ou de la clinique',
              icon: Icons.local_hospital_outlined,
              enabled: !_locating,
              onChanged: (_) => setState(() {}),
            ),
            if (widget.cities.isNotEmpty) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final city in widget.cities)
                    ChoiceChip(
                      label: Text(city),
                      selected: _city == city,
                      showCheckmark: false,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _city == city
                            ? Colors.white
                            : palette.textPrimary,
                      ),
                      side: BorderSide(
                        color: _city == city
                            ? AppColors.primary
                            : palette.border,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: _locating
                          ? null
                          : (_) => setState(() => _city = city),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _onSite,
              activeThumbColor: AppColors.primary,
              onChanged: _locating
                  ? null
                  : (v) => setState(() {
                      _onSite = v;
                      _note = null;
                    }),
              title: Text(
                'Je suis sur place',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              subtitle: Text(
                'Les donneurs auront l’itinéraire exact',
                style: TextStyle(color: palette.textSecondary),
              ),
            ),
            if (_note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _note!,
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                onPressed: _canConfirm ? _confirm : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: palette.border,
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: _locating
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Text(_note == null ? 'Valider' : 'Valider quand même'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
