import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../profile/presentation/providers/zone_provider.dart';
import '../providers/pharmacy_provider.dart';
import '../widgets/pharmacy_card.dart';
import '../widgets/sector_map_preview.dart';

class PharmacyListScreen extends ConsumerStatefulWidget {
  final List<String> medicines;

  const PharmacyListScreen({super.key, this.medicines = const []});

  @override
  ConsumerState<PharmacyListScreen> createState() => _PharmacyListScreenState();
}

class _PharmacyListScreenState extends ConsumerState<PharmacyListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _requestLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    } else {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
    }
    if (mounted) ref.invalidate(userPositionProvider);
  }

  @override
  Widget build(BuildContext context) {
    final pharmacies = ref.watch(filteredPharmaciesProvider);
    final activeFilter = ref.watch(pharmacyFilterProvider);
    final onDutyCount = ref
        .watch(allPharmaciesProvider)
        .where((p) => p.isCurrentlyOnDuty)
        .length;
    final palette = context.palette;
    final city =
        ref.watch(activeZoneProvider).value?.city ??
        ref.watch(guestZoneProvider).city;
    final positionAsync = ref.watch(userPositionProvider);
    final noPosition =
        !positionAsync.isLoading && positionAsync.asData?.value == null;
    final medicines = widget.medicines;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pharmacies',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    onDutyCount > 0 ? '$onDutyCount de garde à $city' : city,
                    style: TextStyle(
                      fontSize: 15,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: palette.textPrimary, fontSize: 16),
                onChanged: (val) {
                  setState(() {});
                  ref.read(pharmacySearchQueryProvider.notifier).setQuery(val);
                },
                decoration: InputDecoration(
                  filled: true,
                  fillColor: palette.surface,
                  hintText: 'Rechercher',
                  hintStyle: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 16,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.search_rounded,
                      color: palette.textSecondary,
                    ),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: palette.textSecondary,
                            size: 20,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                            ref
                                .read(pharmacySearchQueryProvider.notifier)
                                .setQuery('');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: palette.border.withValues(alpha: 0.7),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: palette.border.withValues(alpha: 0.7),
                    ),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                    borderSide: BorderSide(
                      color: AppColors.tealPrimary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _FilterPill(
                    label: 'Ouvertes',
                    selected: activeFilter == PharmacyFilter.openNow,
                    onTap: () => ref
                        .read(pharmacyFilterProvider.notifier)
                        .setFilter(PharmacyFilter.openNow),
                  ),
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: 'De garde',
                    selected: activeFilter == PharmacyFilter.onDutyOnly,
                    onTap: () => ref
                        .read(pharmacyFilterProvider.notifier)
                        .setFilter(PharmacyFilter.onDutyOnly),
                  ),
                  if (noPosition) ...[
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'Près de moi',
                      icon: Icons.near_me_rounded,
                      selected: false,
                      onTap: _requestLocation,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (medicines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final medicine in medicines)
                      Chip(
                        avatar: const Icon(
                          Icons.medication_rounded,
                          size: 18,
                          color: AppColors.tealPrimary,
                        ),
                        label: Text(medicine),
                        side: BorderSide.none,
                        backgroundColor: AppColors.tealPrimary.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.tealPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            if (pharmacies.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 48, 40, 48),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 48,
                      color: palette.textSecondary.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Aucune pharmacie trouvée',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...pharmacies.map(
                (p) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: PharmacyCard(pharmacy: p, medicines: medicines),
                ),
              ),
            const SizedBox(height: 12),
            SectorMapPreview(
              onDutyCount: onDutyCount,
              currentSector: city,
              pharmacies: pharmacies,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? Colors.white : palette.textPrimary;
    return Material(
      color: selected ? AppColors.tealPrimary : palette.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.tealPrimary : palette.border,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: AppColors.tealPrimary),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
