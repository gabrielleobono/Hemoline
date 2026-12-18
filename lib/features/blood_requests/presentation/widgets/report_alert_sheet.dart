import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../auth/presentation/account_gate.dart';

/// Motifs de signalement (valeurs attendues par les règles Firestore et le
/// back-office : `fake`, `wrong_info`, `abuse`, `other`).
const _reasons = <String, String>{
  'fake': 'Fausse alerte ou besoin inexistant',
  'wrong_info': 'Informations incorrectes ou périmées',
  'abuse': 'Contenu abusif ou inapproprié',
  'other': 'Autre problème',
};

/// Feuille « Signaler cette alerte ». Un compte ne peut signaler une alerte
/// qu'une fois ; les invités doivent d'abord se connecter avec Google.
Future<void> showReportAlertSheet({
  required BuildContext context,
  required String alertId,
}) async {
  if (!await requireAccount(context, AccountReason.report)) return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReportAlertSheet(alertId: alertId),
  );
}

class _ReportAlertSheet extends StatefulWidget {
  const _ReportAlertSheet({required this.alertId});

  final String alertId;

  @override
  State<_ReportAlertSheet> createState() => _ReportAlertSheetState();
}

class _ReportAlertSheetState extends State<_ReportAlertSheet> {
  String _reason = 'fake';
  final _noteController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Connectez-vous avec Google (onglet Profil) pour signaler une alerte.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final note = _noteController.text.trim();
    String message = 'Merci, votre signalement a été transmis à l’équipe.';
    try {
      await FirebaseFirestore.instance
          .collection('alertReports')
          .doc('${widget.alertId}_${user.uid}')
          .set({
            'alertId': widget.alertId,
            'reporterUid': user.uid,
            'reason': _reason,
            if (note.isNotEmpty) 'note': note,
            'createdAt': FieldValue.serverTimestamp(),
          });
    } on FirebaseException catch (error) {
      // Le document existe déjà : les règles refusent la réécriture.
      message = error.code == 'permission-denied'
          ? 'Vous avez déjà signalé cette alerte, merci.'
          : 'Impossible d’envoyer le signalement. Réessayez plus tard.';
    } catch (_) {
      message = 'Impossible d’envoyer le signalement. Réessayez plus tard.';
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Signaler cette alerte',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Notre équipe examine chaque signalement.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (value) {
                  if (value != null && !_submitting) {
                    setState(() => _reason = value);
                  }
                },
                child: Column(
                  children: [
                    for (final entry in _reasons.entries)
                      RadioListTile<String>(
                        value: entry.key,
                        contentPadding: EdgeInsets.zero,
                        activeColor: AppColors.primary,
                        title: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 14,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _noteController,
                maxLength: 300,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Précisions (facultatif)',
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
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
                      : const Text(
                          'Envoyer le signalement',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
