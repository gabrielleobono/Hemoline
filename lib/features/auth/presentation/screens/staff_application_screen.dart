import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../data/staff_application_repository.dart';
import '../providers/auth_providers.dart';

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
  void dispose() {
    _name.dispose();
    _facility.dispose();
    _profession.dispose();
    _matricule.dispose();
    super.dispose();
  }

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
    if (_name.text.trim().isEmpty ||
        _facility.text.trim().isEmpty ||
        _profession.text.trim().isEmpty ||
        _matricule.text.trim().isEmpty ||
        _document == null) {
      setState(
        () => _error = 'Remplissez tous les champs et ajoutez le justificatif.',
      );
      return;
    }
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
        const SnackBar(
          content: Text(
            'Votre dossier est envoyé. Il sera vérifié par notre équipe.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Impossible d’envoyer le dossier. Vérifiez votre connexion.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Vérification soignante'),
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'Créer un compte professionnel',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Votre matricule et votre justificatif servent uniquement à vérifier votre qualité de personnel soignant. Le badge vérifié sera attribué par l’équipe.',
            style: TextStyle(color: palette.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 22),
          _field('Nom complet', _name, 'Ex. Dr Jean-Paul Kamga'),
          _field(
            'Établissement de santé',
            _facility,
            'Hôpital ou banque de sang',
          ),
          _field('Fonction', _profession, 'Médecin, infirmier, technicien…'),
          _field(
            'Matricule professionnel',
            _matricule,
            'Votre identifiant officiel',
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _submitting ? null : _pickDocument,
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(
              _document == null
                  ? 'Ajouter le justificatif en photo'
                  : 'Justificatif sélectionné',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 15),
              side: BorderSide(color: palette.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          if (_document != null) ...[
            const SizedBox(height: 8),
            Text(
              'Le document sera conservé dans un espace privé.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: AppColors.primary)),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Envoyer mon dossier'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String hint) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: palette.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: palette.border),
          ),
        ),
      ),
    );
  }
}
