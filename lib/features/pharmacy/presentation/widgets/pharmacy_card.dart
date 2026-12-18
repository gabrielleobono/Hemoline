import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../data/models/pharmacy.dart';

class PharmacyCard extends StatelessWidget {
  final Pharmacy pharmacy;
  final List<String> medicines;

  const PharmacyCard({
    super.key,
    required this.pharmacy,
    this.medicines = const [],
  });

  Future<void> _makeCall(BuildContext context) async {
    final phone = pharmacy.phoneNumber.replaceAll(RegExp(r'\s+'), '');
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de téléphone non disponible')),
      );
      return;
    }
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de lancer l\'appel')),
        );
      }
    }
  }

  Future<void> _openMap() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${pharmacy.latitude},${pharmacy.longitude}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final phone =
        (pharmacy.whatsappNumber.isNotEmpty
                ? pharmacy.whatsappNumber
                : pharmacy.phoneNumber)
            .replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro WhatsApp non disponible')),
      );
      return;
    }

    final lines = medicines.isEmpty
        ? '- [Nom du médicament]'
        : medicines.map((medicine) => '- $medicine').join('\n');
    final controller = TextEditingController(
      text:
          'Bonjour ,\n\n'
          'Je recherche les médicaments suivants :\n\n'
          '$lines\n\n'
          'Pouvez-vous me confirmer leur disponibilité et le prix, s’il vous plaît ?\n\n'
          'Merci.',
    );

    final shouldOpen = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Message WhatsApp',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Vérifiez ou corrigez le message avant de l’envoyer.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              minLines: 8,
              maxLines: 12,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Ouvrir WhatsApp'),
            ),
          ],
        ),
      ),
    );

    final message = controller.text.trim();
    controller.dispose();
    if (shouldOpen != true || message.isEmpty) return;

    final uri = Uri.https('wa.me', '/$phone', {'text': message});
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir WhatsApp')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final subtitleText = pharmacy.formattedDistance.isNotEmpty
        ? '${pharmacy.formattedDistance} \u2022 ${pharmacy.address}'
        : pharmacy.address;
    final onDuty = pharmacy.isOnDuty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.tealPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.local_pharmacy_rounded,
                  color: AppColors.tealPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pharmacy.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitleText,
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
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: onDuty ? AppColors.tealPrimary : AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                onDuty ? 'De garde' : 'Ouverte',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: onDuty ? AppColors.tealPrimary : AppColors.success,
                ),
              ),
              if (pharmacy.dutySchedule.isNotEmpty) ...[
                Text('  ·  ', style: TextStyle(color: palette.textSecondary)),
                Flexible(
                  child: Text(
                    pharmacy.dutySchedule,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: () => _makeCall(context),
                    icon: const Icon(Icons.call_rounded, size: 20),
                    label: const Text('Appeler'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.tealPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _SquareAction(
                icon: Icons.directions_rounded,
                tooltip: 'Itinéraire',
                onPressed: _openMap,
              ),
              const SizedBox(width: 10),
              _SquareAction(
                icon: Icons.chat_rounded,
                tooltip: 'WhatsApp',
                onPressed: () => _openWhatsApp(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 50,
      child: IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.tealPrimary.withValues(alpha: 0.1),
          foregroundColor: AppColors.tealPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: Icon(icon),
      ),
    );
  }
}
