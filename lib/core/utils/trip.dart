import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../services/location_service.dart';

/// Trajet jusqu'au lieu d'une alerte, en langage simple.
abstract final class Trip {
  /// En deçà, on considère la personne déjà sur place.
  static const onSiteKm = 0.15;

  /// Vitesse moyenne en ville (taxi, moto, embouteillages).
  static const _cityKmPerHour = 15;

  /// Distance en km, ou `null` si une des deux positions manque.
  static double? km(Position? from, GeoPoint? to) {
    if (from == null || to == null) return null;
    // (0, 0) : position absente enregistrée par défaut.
    if (to.latitude == 0 && to.longitude == 0) return null;
    return LocationService.distanceInKm(
      startLatitude: from.latitude,
      startLongitude: from.longitude,
      endLatitude: to.latitude,
      endLongitude: to.longitude,
    );
  }

  /// « 2,4 km » — ou « Sur place ».
  static String distance(double km) => km < onSiteKm
      ? 'Sur place'
      : '${km.toStringAsFixed(km < 10 ? 1 : 0).replaceAll('.', ',')} km';

  /// « 2,4 km · env. 10 min » — ou « Vous êtes sur place ».
  static String label(double km) {
    if (km < onSiteKm) return 'Vous êtes sur place';
    final minutes = (km / _cityKmPerHour * 60).round().clamp(3, 600);
    final duration = minutes < 60
        ? '$minutes min'
        : '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
    return '${distance(km)} · env. $duration';
  }
}
