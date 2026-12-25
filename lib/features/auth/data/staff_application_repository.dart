import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../../../core/api/nkulsante_api.dart';

class StaffApplication {
  const StaffApplication({
    required this.uid,
    required this.fullName,
    required this.facilityName,
    required this.profession,
    required this.matricule,
    required this.documentPath,
    required this.status,
  });

  final String uid;
  final String fullName;
  final String facilityName;
  final String profession;
  final String matricule;
  final String documentPath;
  final String status;

  factory StaffApplication.fromFirestore(
    String uid,
    Map<String, dynamic> data,
  ) {
    return StaffApplication(
      uid: uid,
      fullName: data['fullName'] as String? ?? '',
      facilityName: data['facilityName'] as String? ?? '',
      profession: data['profession'] as String? ?? '',
      matricule: data['matricule'] as String? ?? '',
      documentPath: data['documentPath'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
    );
  }
}

class StaffApplicationRepository {
  StaffApplicationRepository({
    FirebaseFirestore? firestore,
    http.Client? client,
    Future<Map<String, String>?> Function()? headersProvider,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _client = client ?? http.Client(),
       _headers = headersProvider ?? NkulSanteApi.authHeaders;

  final FirebaseFirestore _firestore;
  final http.Client _client;
  final Future<Map<String, String>?> Function() _headers;

  Stream<StaffApplication?> watch(String uid) {
    return _firestore
        .collection('staffApplications')
        .doc(uid)
        .snapshots()
        .map(
          (doc) => doc.exists
              ? StaffApplication.fromFirestore(uid, doc.data()!)
              : null,
        );
  }

  Future<void> submit({
    required String uid,
    required String fullName,
    required String facilityName,
    required String profession,
    required String matricule,
    required File document,
  }) async {
    await _uploadDocument(document);
    await _firestore.collection('staffApplications').doc(uid).set({
      'uid': uid,
      'fullName': fullName,
      'facilityName': facilityName,
      'profession': profession,
      'matricule': matricule,
      'documentPath': 'staff-documents/$uid',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Le justificatif est envoyé au back-office NkulSanté (disque privé du
  /// serveur), pas à Firebase Storage : l'API vérifie le jeton de
  /// l'utilisateur et le type réel du fichier.
  Future<void> _uploadDocument(File document) async {
    final url = NkulSanteApi.endpoint('staff-documents');
    final headers = await _headers();
    if (url.isEmpty || headers == null) {
      throw StateError('API NkulSanté indisponible ou utilisateur déconnecté.');
    }
    final response = await _client
        .post(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode({
            'image': base64Encode(await document.readAsBytes()),
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode != 201) {
      throw StateError(
        'Envoi du justificatif refusé (${response.statusCode}).',
      );
    }
  }
}
