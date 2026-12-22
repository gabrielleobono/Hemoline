import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../profile/presentation/providers/zone_provider.dart';
import '../../data/models/pharmacy.dart';
import '../../data/repositories/pharmacy_repository.dart';

enum PharmacyFilter { openNow, onDutyOnly }

final pharmacyRepositoryProvider = Provider<PharmacyRepository>((ref) {
  return PharmacyRepository();
});

final userPositionProvider = FutureProvider<Position?>((ref) async {
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) return null;
  }
  if (permission == LocationPermission.deniedForever) return null;

  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 4),
      ),
    );
  } catch (_) {
    return null;
  }
});

class PharmacySearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String q) => state = q;
}

final pharmacySearchQueryProvider =
    NotifierProvider<PharmacySearchQueryNotifier, String>(
      PharmacySearchQueryNotifier.new,
    );

class PharmacyFilterNotifier extends Notifier<PharmacyFilter> {
  @override
  PharmacyFilter build() => PharmacyFilter.openNow;

  void setFilter(PharmacyFilter f) => state = f;
}

final pharmacyFilterProvider =
    NotifierProvider<PharmacyFilterNotifier, PharmacyFilter>(
      PharmacyFilterNotifier.new,
    );

/// Rayon de recherche par défaut : 10 km, utile en zone urbaine sans exclure
/// les quartiers voisins. Si la position est indisponible, aucune coupure
/// artificielle n’est appliquée et la liste officielle reste visible.
const pharmacySearchRadiusInMeters = 10000.0;

final rawPharmaciesStreamProvider = StreamProvider.autoDispose<List<Pharmacy>>((
  ref,
) async* {
  final zone = await ref.watch(activeZoneProvider.future);
  final repo = ref.watch(pharmacyRepositoryProvider);
  yield* repo.watchPharmacies(country: zone.country, region: zone.region);
});

/// Toutes les pharmacies officielles du secteur, sans la
/// recherche texte ni le filtre "de garde uniquement" appliqués — sert à
/// calculer des stats globales (ex: compteur "de garde actives") qui ne
/// doivent pas varier avec ce que l'utilisateur tape ou filtre.
final allPharmaciesProvider = Provider<List<Pharmacy>>((ref) {
  final pharmaciesAsync = ref.watch(rawPharmaciesStreamProvider);
  return pharmaciesAsync.asData?.value ?? const <Pharmacy>[];
});

final filteredPharmaciesProvider = Provider<List<Pharmacy>>((ref) {
  final query = ref.watch(pharmacySearchQueryProvider).trim().toLowerCase();
  final filter = ref.watch(pharmacyFilterProvider);
  final userPos = ref.watch(userPositionProvider).asData?.value;

  final pharmacies = ref.watch(allPharmaciesProvider);

  var list = pharmacies.map((pharmacy) {
    if (userPos != null &&
        pharmacy.latitude != 0.0 &&
        pharmacy.longitude != 0.0) {
      final distance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        pharmacy.latitude,
        pharmacy.longitude,
      );
      return pharmacy.copyWith(distanceInMeters: distance);
    }
    return pharmacy;
  }).toList();

  if (userPos != null) {
    // La position du téléphone comporte une incertitude. On évite donc
    // d'exclure une pharmacie située juste à la limite du rayon, sans jamais
    // laisser cette marge dépasser 500 m.
    final accuracyMargin = userPos.accuracy.clamp(0.0, 500.0).toDouble();
    final effectiveRadius = pharmacySearchRadiusInMeters + accuracyMargin;
    final nearby = list
        .where(
          (pharmacy) =>
              pharmacy.distanceInMeters != null &&
              pharmacy.distanceInMeters! <= effectiveRadius,
        )
        .toList();
    // Personne loin de la ville affichée (autre ville choisie, ou GPS
    // imprécis) : plutôt qu'une liste vide, on montre toute la ville, triée
    // par distance.
    if (nearby.isNotEmpty) list = nearby;
  }

  // Les pharmacies fermées (d'après leurs horaires) et non de garde ne sont
  // jamais affichées. Sans horaires renseignés, seule la garde compte.
  list = list
      .where((pharmacy) => pharmacy.isOpenNow || pharmacy.isCurrentlyOnDuty)
      .toList();

  // Filtrage : Officines de garde confirmée uniquement
  if (filter == PharmacyFilter.onDutyOnly) {
    list = list.where((p) => p.isCurrentlyOnDuty).toList();
  }

  // Filtrage par texte de recherche
  if (query.isNotEmpty) {
    list = list.where((p) {
      final matchName = p.name.toLowerCase().contains(query);
      final matchAddr = p.address.toLowerCase().contains(query);
      final matchNeigh = p.neighborhood.toLowerCase().contains(query);
      return matchName || matchAddr || matchNeigh;
    }).toList();
  }

  // Tri par proximité puis statut de garde
  list.sort((a, b) {
    if (a.distanceInMeters != null && b.distanceInMeters != null) {
      return a.distanceInMeters!.compareTo(b.distanceInMeters!);
    }
    if (a.isCurrentlyOnDuty && !b.isCurrentlyOnDuty) return -1;
    if (!a.isCurrentlyOnDuty && b.isCurrentlyOnDuty) return 1;
    return a.name.compareTo(b.name);
  });

  return list;
});
