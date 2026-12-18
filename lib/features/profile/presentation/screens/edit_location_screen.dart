import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../auth/data/datasources/africa_locations.dart';
import '../providers/profile_providers.dart';

/// "Ma ville" : même choix qu'à la création du profil. La région (utilisée
/// pour filtrer urgences et pharmacies) se déduit de la ville.
class EditLocationScreen extends ConsumerStatefulWidget {
  const EditLocationScreen({super.key});

  @override
  ConsumerState<EditLocationScreen> createState() => _EditLocationScreenState();
}

class _EditLocationScreenState extends ConsumerState<EditLocationScreen> {
  String? _country;
  String? _city;
  String? _initialCountry;
  String? _initialCity;
  bool _isSubmitting = false;
  String? _errorMessage;

  void _initFrom(String country, String city) {
    if (_initialCountry != null) return;
    _initialCountry = country;
    _initialCity = city;
    _country = country;
    _city = city;
  }

  bool get _changed =>
      _city != null && (_country != _initialCountry || _city != _initialCity);

  Future<void> _submit() async {
    final country = _country;
    final city = _city;
    if (country == null || city == null) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(profileLocationControllerProvider)
          .updateLocation(
            country: country,
            city: city,
            region: AfricaLocations.defaultRegionFor(country, city),
          )
          .timeout(const Duration(seconds: 6), onTimeout: () {});
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Pas de connexion. Réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final profile = ref.watch(userProfileProvider).asData?.value;
    if (profile != null) _initFrom(profile.country, profile.city);

    return HemoPage(
      title: 'Ma ville',
      subtitle: 'Vous verrez les urgences autour d’elle.',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_errorMessage != null) HemoError(_errorMessage!),
          HemoButton(
            label: 'Enregistrer',
            loading: _isSubmitting,
            onPressed: _changed ? _submit : null,
          ),
        ],
      ),
      children: profile == null
          ? const [
              Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
            ]
          : [
              for (final entry in AfricaLocations.citiesByCountry.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                  child: Text(
                    '${AfricaLocations.flagByCountry[entry.key] ?? ''}  ${entry.key}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final city in entry.value)
                      HemoChip(
                        label: city,
                        selected: _country == entry.key && _city == city,
                        onTap: _isSubmitting
                            ? null
                            : () => setState(() {
                                _country = entry.key;
                                _city = city;
                              }),
                      ),
                  ],
                ),
              ],
            ],
    );
  }
}
