// ignore_for_file: avoid_print
// Script de seed multi-pays pour NkulSanté (FFCS 2026) — version corrigée.
// Couvre les 4 pays de l'équipe : Cameroun, Bénin, Burundi, RD Congo.
//
// Corrections par rapport à la version d'origine :
// - bloodAlerts (pas blood_alerts) : nom de collection réel utilisé par
//   l'app, voir blood_alert_repository.dart.
// - Schéma des alertes aligné sur BloodAlert.fromFirestore (recipientBloodGroup,
//   criticality, units, ... au lieu de bloodType/urgency/unitsNeeded).
// - Plus de `patientName` : interdit par firestore.rules (aucune donnée
//   nominative de patient ne doit être stockée).
// - Ajout de createdBy/source/alertBadgeVariant : requis par la règle de
//   création stricte de bloodAlerts (un citoyen connecté peut créer une
//   alerte sans assouplir aucune règle, à condition d'avoir ces champs).
//
// hospitals/pharmacies utilisent des ids explicites via set(merge:true),
// ce qui nécessite une règle `allow write` temporairement assouplie sur ces
// deux collections (voir firestore.rules) — bloodAlerts n'en a pas besoin.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:nkulsante/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final user = await FirebaseAuth.instance
      .authStateChanges()
      .firstWhere((u) => u != null)
      .timeout(const Duration(seconds: 10));
  if (user == null) {
    print('Aucun utilisateur connecté sur cet appareil — abandon.');
    return;
  }
  print('Connecté comme ${user.uid}');

  final firestore = FirebaseFirestore.instance;

  print('=== Démarrage du Seed NkulSanté Multi-Pays ===');

  await _seedHospitals(firestore);
  await _seedPharmacies(firestore);
  await _seedTestAlerts(firestore, user.uid);

  print('=== Seed NkulSanté terminé avec succès ===');
}

/// 1. HÔPITAUX DE RÉFÉRENCE (4 PAYS)
Future<void> _seedHospitals(FirebaseFirestore firestore) async {
  print('\n-- Peuplement des hôpitaux --');
  final col = firestore.collection('hospitals');

  final hospitals = [
    {
      'id': 'hosp_cm_yde_central',
      'name': 'Hôpital Central de Yaoundé (HCY)',
      'address': 'Rue Henri Dunant, Yaoundé',
      'phone': '+237222234020',
      'city': 'Yaoundé',
      'region': 'Centre',
      'country': 'Cameroun',
      'location': const GeoPoint(3.8732, 11.5167),
    },
    {
      'id': 'hosp_cm_yde_chu',
      'name': 'Centre Hospitalier et Universitaire de Yaoundé (CHU)',
      'address': 'Melen, Yaoundé',
      'phone': '+237222230005',
      'city': 'Yaoundé',
      'region': 'Centre',
      'country': 'Cameroun',
      'location': const GeoPoint(3.8586, 11.4984),
    },
    {
      'id': 'hosp_cm_dla_laquintinie',
      'name': 'Hôpital Laquintinie de Douala',
      'address': 'Boulevard de la Liberté, Akwa, Douala',
      'phone': '+237233421540',
      'city': 'Douala',
      'region': 'Littoral',
      'country': 'Cameroun',
      'location': const GeoPoint(4.0531, 9.7042),
    },
    {
      'id': 'hosp_bj_cotonou_cnhu',
      'name': 'CNHU Hubert Koutoukou Maga (CNHU-HKM)',
      'address': 'Avenue Jean-Paul II, Cotonou',
      'phone': '+22921300656',
      'city': 'Cotonou',
      'region': 'Littoral',
      'country': 'Bénin',
      'location': const GeoPoint(6.3542, 2.4109),
    },
    {
      'id': 'hosp_bi_bujumbura_chuk',
      'name': 'Centre Hospitalo-Universitaire de Kamenge (CHUK)',
      'address': 'Boulevard Mwewi Gisabo, Kamenge, Bujumbura',
      'phone': '+25722233704',
      'city': 'Bujumbura',
      'region': 'Bujumbura',
      'country': 'Burundi',
      'location': const GeoPoint(-3.3563, 29.3854),
    },
    {
      'id': 'hosp_cd_kinshasa_ngaliema',
      'name': 'Clinique Ngaliema',
      'address': 'Avenue des Cliniques, Gombe, Kinshasa',
      'phone': '+243810044920',
      'city': 'Kinshasa',
      'region': 'Kinshasa',
      'country': 'RD Congo',
      'location': const GeoPoint(-4.3050, 15.2850),
    },
  ];

  for (final h in hospitals) {
    final id = h['id'] as String;
    final data = Map<String, dynamic>.from(h)..remove('id');
    await col.doc(id).set(data, SetOptions(merge: true));
    print(
      'Hôpital synchronisé : ${h['name']} (${h['country']} / ${h['region']})',
    );
  }
}

/// 2. PHARMACIES (MULTI-PAYS)
Future<void> _seedPharmacies(FirebaseFirestore firestore) async {
  print('\n-- Peuplement des pharmacies --');
  final col = firestore.collection('pharmacies');

  final pharmacies = [
    {
      'id': 'pharm_cm_dla_centre',
      'name': 'Pharmacie du Centre',
      'address': 'Boulevard de la Liberté, Akwa',
      'neighborhood': 'Akwa, Douala',
      'phoneNumber': '+237699001122',
      'latitude': 4.0505,
      'longitude': 9.7042,
      'city': 'Douala',
      'region': 'Littoral',
      'country': 'Cameroun',
      'isOnDuty': true,
      'dutySchedule': 'Garde 24h/24 cette semaine',
      'isVerified': true,
      'services': ['Garde de nuit', 'Urgences', 'Conseil'],
      'availableMedicines': <String>[],
    },
    {
      'id': 'pharm_cm_dla_palmiers',
      'name': 'Pharmacie des Palmiers',
      'address': 'Rue Joss, Bonanjo',
      'neighborhood': 'Bonanjo, Douala',
      'phoneNumber': '+237677334455',
      'latitude': 4.0431,
      'longitude': 9.6912,
      'city': 'Douala',
      'region': 'Littoral',
      'country': 'Cameroun',
      'isOnDuty': true,
      'dutySchedule': "De garde jusqu'à lundi 08h",
      'isVerified': true,
      'services': ['Garde', 'Oxygène', 'Premiers soins'],
      'availableMedicines': <String>[],
    },
    {
      'id': 'pharm_cm_yde_bastos',
      'name': 'Pharmacie Bastos',
      'address': 'Avenue Winston Churchill',
      'neighborhood': 'Bastos, Yaoundé',
      'phoneNumber': '+237691223344',
      'latitude': 3.8821,
      'longitude': 11.5135,
      'city': 'Yaoundé',
      'region': 'Centre',
      'country': 'Cameroun',
      'isOnDuty': true,
      'dutySchedule': 'Garde de nuit permanente',
      'isVerified': true,
      'services': ['Urgences 24h/24', 'Vaccination'],
      'availableMedicines': <String>[],
    },
    {
      'id': 'pharm_bj_cot_campguezo',
      'name': 'Pharmacie Camp Guézo',
      'address': 'Avenue Jean-Paul II',
      'neighborhood': 'Camp Guézo, Cotonou',
      'phoneNumber': '+22921315555',
      'latitude': 6.3650,
      'longitude': 2.4250,
      'city': 'Cotonou',
      'region': 'Littoral',
      'country': 'Bénin',
      'isOnDuty': true,
      'dutySchedule': 'Garde permanente 24h/24',
      'isVerified': true,
      'services': ['Garde 24h/24', 'Urgences'],
      'availableMedicines': <String>[],
    },
    {
      'id': 'pharm_bi_buj_centrale',
      'name': 'Pharmacie Centrale de Bujumbura',
      'address': 'Chaussée Prince Louis Rwagasore',
      'neighborhood': 'Centre-Ville, Bujumbura',
      'phoneNumber': '+25722222345',
      'latitude': -3.3820,
      'longitude': 29.3640,
      'city': 'Bujumbura',
      'region': 'Bujumbura',
      'country': 'Burundi',
      'isOnDuty': true,
      'dutySchedule': 'Garde 24h/24',
      'isVerified': true,
      'services': ['Garde', 'Dépannage'],
      'availableMedicines': <String>[],
    },
    {
      'id': 'pharm_cd_kin_30juin',
      'name': 'Pharmacie du 30 Juin',
      'address': 'Boulevard du 30 Juin',
      'neighborhood': 'Gombe, Kinshasa',
      'phoneNumber': '+243815000000',
      'latitude': -4.3020,
      'longitude': 15.3050,
      'city': 'Kinshasa',
      'region': 'Kinshasa',
      'country': 'RD Congo',
      'isOnDuty': true,
      'dutySchedule': 'Garde 24h/24',
      'isVerified': true,
      'services': ['Garde 24h/24', 'Conseil'],
      'availableMedicines': <String>[],
    },
  ];

  for (final p in pharmacies) {
    final id = p['id'] as String;
    final data = Map<String, dynamic>.from(p)..remove('id');
    await col.doc(id).set(data, SetOptions(merge: true));
    print('Pharmacie synchronisée : ${p['name']} (${p['country']})');
  }
}

/// 3. ALERTES DE SANG DE TEST PAR PAYS — schéma aligné sur BloodAlert et sur
/// la règle de création stricte (pas d'assouplissement nécessaire).
Future<void> _seedTestAlerts(FirebaseFirestore firestore, String uid) async {
  print('\n-- Peuplement des alertes de sang de test --');
  final col = firestore.collection('bloodAlerts');
  final now = DateTime.now();

  final alerts = [
    {
      'recipientBloodGroup': 'O-',
      'compatibleGroups': ['O-'],
      'hospitalName': 'Hôpital Central de Yaoundé (HCY)',
      'hospitalId': 'hosp_cm_yde_central',
      'district': 'Yaoundé',
      'region': 'Centre',
      'country': 'Cameroun',
      'contactPhone': '+237699001122',
      'criticality': 'critical',
      'units': 3,
      'serviceInfo': 'Urgences chirurgicales',
      'minutesAgo': 60,
    },
    {
      'recipientBloodGroup': 'A+',
      'compatibleGroups': ['O-', 'O+', 'A-', 'A+'],
      'hospitalName': 'Hôpital Laquintinie de Douala',
      'hospitalId': 'hosp_cm_dla_laquintinie',
      'district': 'Douala',
      'region': 'Littoral',
      'country': 'Cameroun',
      'contactPhone': '+237655889900',
      'criticality': 'critical',
      'units': 4,
      'serviceInfo': 'Maternité',
      'minutesAgo': 45,
    },
    {
      'recipientBloodGroup': 'B+',
      'compatibleGroups': ['O-', 'O+', 'B-', 'B+'],
      'hospitalName': 'CNHU Hubert Koutoukou Maga (CNHU-HKM)',
      'hospitalId': 'hosp_bj_cotonou_cnhu',
      'district': 'Cotonou',
      'region': 'Littoral',
      'country': 'Bénin',
      'contactPhone': '+22997001122',
      'criticality': 'high',
      'units': 2,
      'serviceInfo': 'Traumatologie',
      'minutesAgo': 120,
    },
    {
      'recipientBloodGroup': 'O+',
      'compatibleGroups': ['O-', 'O+'],
      'hospitalName': 'Centre Hospitalo-Universitaire de Kamenge (CHUK)',
      'hospitalId': 'hosp_bi_bujumbura_chuk',
      'district': 'Bujumbura',
      'region': 'Bujumbura',
      'country': 'Burundi',
      'contactPhone': '+25779001122',
      'criticality': 'critical',
      'units': 2,
      'serviceInfo': 'Pédiatrie',
      'minutesAgo': 30,
    },
    {
      'recipientBloodGroup': 'AB+',
      'compatibleGroups': ['O-', 'O+', 'A-', 'A+', 'B-', 'B+', 'AB-', 'AB+'],
      'hospitalName': 'Clinique Ngaliema',
      'hospitalId': 'hosp_cd_kinshasa_ngaliema',
      'district': 'Kinshasa',
      'region': 'Kinshasa',
      'country': 'RD Congo',
      'contactPhone': '+24381001122',
      'criticality': 'high',
      'units': 2,
      'serviceInfo': 'Chirurgie',
      'minutesAgo': 240,
    },
  ];

  for (final a in alerts) {
    final units = a['units'] as int;
    final hospitalName = a['hospitalName'] as String;
    final doc = await col.add({
      'recipientBloodGroup': a['recipientBloodGroup'],
      'compatibleGroups': a['compatibleGroups'],
      'units': units,
      'criticality': a['criticality'],
      'hospitalId': a['hospitalId'],
      'createdBy': uid,
      'country': a['country'],
      'region': a['region'],
      'status': 'open',
      'createdAt': Timestamp.fromDate(
        now.subtract(Duration(minutes: a['minutesAgo'] as int)),
      ),
      'expiresAt': Timestamp.fromDate(now.add(const Duration(hours: 24))),
      'hospitalName': hospitalName,
      'serviceInfo': a['serviceInfo'],
      'contactPhone': a['contactPhone'],
      'district': a['district'],
      'distanceKm': 0,
      'alertBadgeLabel': 'Alerte citoyenne',
      'alertBadgeVariant': 'citizen',
      'source': 'citizen',
      'bloodGroupTagLabel': a['recipientBloodGroup'],
      'ctaSubtitleText': '$units poche(s) · $hospitalName',
    });
    print(
      'Alerte créée : ${a['recipientBloodGroup']} (${a['country']} / ${a['district']}) -> ${doc.id}',
    );
  }
}
