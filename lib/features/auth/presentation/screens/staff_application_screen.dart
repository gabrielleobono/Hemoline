import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/staff_application_repository.dart';
import '../providers/auth_providers.dart';

/// "Je suis soignant" : dossier de vérification (mêmes champs qu'à la
/// création du profil). Le badge vérifié est attribué depuis le back-office.
class StaffApplicationScreen extends ConsumerStatefulWidget {
  const StaffApplicationScreen({super.key});

  @override
  ConsumerState<StaffApplicationScreen> createState() =>
      _StaffApplicationScreenState();
}

class _StaffApplicationScreenState
    extends ConsumerState<StaffApplicationScreen> {
  final _name = TextEditingController();
  final _facility = TextEditingController();
  final _profession = TextEditingController();
  final _matricule = TextEditingController();
  File? _document;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(userProfileProvider).asData?.value?.displayName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _facility.dispose();
    _profession.dispose();
    _matricule.dispose();
    super.dispose();
  }

  bool get _complete =>
      _name.text.trim().isNotEmpty &&
      _facility.text.trim().isNotEmpty &&
      _profession.text.trim().isNotEmpty &&
      _matricule.text.trim().isNotEmpty &&
      _document != null;

  Future<void> _pickDocument() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (image != null && mounted) setState(() => _document = File(image.path));
  }

  Future<void> _submit() async {
    if (!_complete) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await StaffApplicationRepository().submit(
        uid: user.uid,
        fullName: _name.text.trim(),
        facilityName: _facility.text.trim(),
        profession: _profession.text.trim(),
        matricule: _matricule.text.trim(),
        document: _document!,
      );
      if (!mounted) return;
      context.go(AppRoutes.home);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dossier envoyé. Nous le vérifions.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Envoi impossible. Vérifiez votre connexion.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    void refresh(String _) => setState(() {});
    return HemoPage(
      title: 'Je suis soignant',
      subtitle: 'Obtenez le badge vérifié sur vos alertes.',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) HemoError(_error!),
          HemoButton(
            label: 'Envoyer mon dossier',
            loading: _submitting,
            onPressed: _complete ? _submit : null,
          ),
        ],
      ),
      children: [
        HemoField(
          controller: _name,
          hint: 'Nom complet',
          icon: Icons.person_outline_rounded,
          capitalization: TextCapitalization.words,
          action: TextInputAction.next,
          enabled: !_submitting,
          onChanged: refresh,
        ),
        const SizedBox(height: 12),
        HemoField(
          controller: _facility,
          hint: 'Établissement',
          icon: Icons.local_hospital_outlined,
          capitalization: TextCapitalization.words,
          action: TextInputAction.next,
          enabled: !_submitting,
          onChanged: refresh,
        ),
        const SizedBox(height: 12),
        HemoField(
          controller: _profession,
          hint: 'Fonction',
          icon: Icons.badge_outlined,
          capitalization: TextCapitalization.sentences,
          action: TextInputAction.next,
          enabled: !_submitting,
          onChanged: refresh,
        ),
        const SizedBox(height: 12),
        HemoField(
          controller: _matricule,
          hint: 'Matricule',
          icon: Icons.tag_rounded,
          action: TextInputAction.done,
          enabled: !_submitting,
          onChanged: refresh,
        ),
        const SizedBox(height: 20),
        HemoChoiceCard(
          icon: _document == null
              ? Icons.add_a_photo_outlined
              : Icons.task_alt_rounded,
          title: _document == null ? 'Justificatif' : 'Justificatif ajouté',
          caption: _document == null
              ? 'Photo de carte ou d’attestation'
              : 'Toucher pour changer',
          selected: _document != null,
          onTap: _submitting ? null : _pickDocument,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 16,
              color: context.palette.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Visible uniquement par l’équipe NkulSanté.',
                style: TextStyle(
                  fontSize: 14,
                  color: context.palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
