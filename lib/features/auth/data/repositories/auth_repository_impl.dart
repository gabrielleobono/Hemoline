import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

/// Identifiant client OAuth « Web » du projet Firebase. Sur Android, le
/// plugin le lit tout seul dans `google-services.json` (ressource
/// `default_web_client_id`) : ce define n'est utile que pour le forcer.
const _serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._firebaseAuth, {GoogleSignIn? googleSignIn})
    : _google = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _google;

  /// `initialize` ne doit être appelé qu'une fois par lancement de l'app.
  static Future<void>? _initialization;

  Future<void> _ensureGoogleReady() {
    return _initialization ??= _google.initialize(
      serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
    );
  }

  UserEntity _toEntity(User user) => UserEntity(
    uid: user.uid,
    email: user.email,
    displayName: user.displayName,
    phoneNumber: user.phoneNumber,
    isAnonymous: user.isAnonymous,
  );

  @override
  Stream<UserEntity?> authStateChanges() {
    return _firebaseAuth.authStateChanges().map(
      (user) => user == null ? null : _toEntity(user),
    );
  }

  @override
  UserEntity? get currentUser {
    final user = _firebaseAuth.currentUser;
    return user == null ? null : _toEntity(user);
  }

  /// Ouvre le sélecteur de compte Google et renvoie l'identifiant Firebase
  /// correspondant, ou `null` si l'utilisateur annule.
  Future<AuthCredential?> _pickGoogleCredential() async {
    await _ensureGoogleReady();
    final GoogleSignInAccount account;
    try {
      account = await _google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google n’a pas renvoyé de jeton d’identité.');
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<UserEntity?> signInWithGoogle() async {
    if (kIsWeb) {
      final result = await _firebaseAuth.signInWithPopup(GoogleAuthProvider());
      return result.user == null ? null : _toEntity(result.user!);
    }

    final credential = await _pickGoogleCredential();
    if (credential == null) return null;

    final current = _firebaseAuth.currentUser;
    UserCredential result;
    if (current != null && current.isAnonymous) {
      try {
        // Garde l'uid de la session invité : rien n'est perdu.
        result = await current.linkWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        // Ce compte Google existe déjà : on s'y connecte simplement, la
        // session invité est abandonnée.
        if (e.code != 'credential-already-in-use' &&
            e.code != 'email-already-in-use') {
          rethrow;
        }
        result = await _firebaseAuth.signInWithCredential(
          e.credential ?? credential,
        );
      }
    } else {
      result = await _firebaseAuth.signInWithCredential(credential);
    }

    final user = result.user;
    if (user == null) throw StateError('Connexion Google impossible.');
    return _toEntity(user);
  }

  @override
  Future<UserEntity> signInAnonymously() async {
    final result = await _firebaseAuth.signInAnonymously();
    final user = result.user;
    if (user == null) {
      throw StateError('Connexion anonyme Firebase impossible.');
    }
    return _toEntity(user);
  }

  @override
  Future<void> signOut() async {
    if (!kIsWeb) {
      // Sans ça, le prochain « Continuer avec Google » reprendrait le même
      // compte sans proposer d'en choisir un autre.
      try {
        await _ensureGoogleReady();
        await _google.signOut();
      } catch (_) {}
    }
    await _firebaseAuth.signOut();
  }

  @override
  Future<bool> deleteAccount() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return true;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login' || kIsWeb) rethrow;
      final credential = await _pickGoogleCredential();
      if (credential == null) return false;
      await user.reauthenticateWithCredential(credential);
      await user.delete();
    }
    if (!kIsWeb) {
      try {
        await _ensureGoogleReady();
        await _google.disconnect();
      } catch (_) {}
    }
    return true;
  }
}
