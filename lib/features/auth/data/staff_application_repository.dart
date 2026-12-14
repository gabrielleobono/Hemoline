import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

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
    FirebaseStorage? storage,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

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
    final path = 'staffApplications/$uid/verification_document.jpg';
    await _storage
        .ref(path)
        .putFile(document, SettableMetadata(contentType: 'image/jpeg'));
    await _firestore.collection('staffApplications').doc(uid).set({
      'uid': uid,
      'fullName': fullName,
      'facilityName': facilityName,
      'profession': profession,
      'matricule': matricule,
      'documentPath': path,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
