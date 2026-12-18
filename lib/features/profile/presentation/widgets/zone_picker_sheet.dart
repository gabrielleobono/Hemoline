import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../auth/data/datasources/africa_locations.dart';
import '../providers/zone_provider.dart';

/// Choix de la ville en un tap, sans compte : les urgences et pharmacies
/// affichées suivent cette ville.
Future<void> showZonePicker(BuildContext context, WidgetRef ref) {
  final current = ref.read(guestZoneProvider);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    builder: (sheetContext) {
      final palette = sheetContext.palette;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Text(
                'Votre ville',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: palette.textPrimary,
                ),
              ),
            ),
            for (final entry in AfricaLocations.citiesByCountry.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                child: Text(
                  '${AfricaLocations.flagByCountry[entry.key] ?? ''}  '
                  '${entry.key}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              for (final city in entry.value)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(
                    city,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                  trailing: current.country == entry.key && current.city == city
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () {
                    ref
                        .read(guestZoneProvider.notifier)
                        .select(country: entry.key, city: city);
                    Navigator.of(sheetContext).pop();
                  },
                ),
            ],
          ],
        ),
      );
    },
  );
}
