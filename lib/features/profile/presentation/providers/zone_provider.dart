import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/services/app_prefs.dart';
import '../../../auth/data/datasources/africa_locations.dart';
import '../../../pharmacy/presentation/providers/pharmacy_provider.dart';
import 'profile_providers.dart';

/// Zone géographique utilisée pour filtrer les urgences et les pharmacies.
class GeoZone {
  const GeoZone({
    required this.country,
    required this.city,
    required this.region,
  });

  final String country;
  final String city;
  final String region;

  factory GeoZone.of(String country, String city) => GeoZone(
    country: country,
    city: city,
    region: AfricaLocations.defaultRegionFor(country, city),
  );

  static const defaultCountry = 'Cameroun';
  static const defaultCity = 'Douala';
}

/// Ville d'un visiteur sans compte, gardée sur l'appareil : il voit tout de
/// suite les urgences et pharmacies d'une ville réelle, sans s'inscrire.
///
/// Tant qu'il n'a pas choisi lui-même, on prend la ville proposée la plus
/// proche de sa position (Douala si la position est inconnue).
class GuestZoneNotifier extends Notifier<GeoZone> {
  /// Au-delà, la ville la plus proche n'a plus de sens : on garde Douala.
  static const _maxAutoDistanceMeters = 120000.0;

  @override
  GeoZone build() {
    ref.listen(userPositionProvider, (_, next) {
      final position = next.asData?.value;
      if (position == null || AppPrefs.guestCity != null) return;
      final nearest = _nearestCity(position.latitude, position.longitude);
      if (nearest != null) state = GeoZone.of(nearest.$1, nearest.$2);
    }, fireImmediately: true);

    final country = AppPrefs.guestCountry;
    final city = AppPrefs.guestCity;
    final cities = AfricaLocations.citiesByCountry[country];
    if (country != null && city != null && cities != null) {
      return GeoZone.of(country, city);
    }
    return GeoZone.of(GeoZone.defaultCountry, GeoZone.defaultCity);
  }

  static (String, String)? _nearestCity(double lat, double lng) {
    (String, String)? best;
    var bestDistance = double.infinity;
    AfricaLocations.coordinatesByCity.forEach((country, cities) {
      cities.forEach((city, coords) {
        final d = Geolocator.distanceBetween(lat, lng, coords.$1, coords.$2);
        if (d < bestDistance) {
          bestDistance = d;
          best = (country, city);
        }
      });
    });
    return bestDistance <= _maxAutoDistanceMeters ? best : null;
  }

  Future<void> select({required String country, required String city}) async {
    state = GeoZone.of(country, city);
    await AppPrefs.setGuestZone(country: country, city: city);
  }
}

final guestZoneProvider = NotifierProvider<GuestZoneNotifier, GeoZone>(
  GuestZoneNotifier.new,
);

/// Zone active : celle du profil si l'utilisateur en a un, sinon celle
/// choisie sur l'appareil.
final activeZoneProvider = FutureProvider<GeoZone>((ref) async {
  final guestZone = ref.watch(guestZoneProvider);
  try {
    final profile = await ref.watch(userProfileProvider.future);
    if (profile != null &&
        profile.country.isNotEmpty &&
        profile.region.isNotEmpty) {
      return GeoZone(
        country: profile.country,
        city: profile.city,
        region: profile.region,
      );
    }
  } catch (_) {
    // Profil illisible (hors ligne…) : on garde la zone de l'appareil.
  }
  return guestZone;
});

/// `true` si la zone vient d'un profil (modifiable dans « Ma localisation »)
/// plutôt que de l'appareil.
final zoneFromProfileProvider = Provider<bool>((ref) {
  final profile = ref.watch(userProfileProvider).asData?.value;
  return profile != null &&
      profile.country.isNotEmpty &&
      profile.region.isNotEmpty;
});
