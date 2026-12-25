import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Jeton fourni à chaque requête vers l'API NkulSanté.
typedef TokenProvider = Future<String?> Function();

/// API mobile du back-office NkulSanté (proxy des modèles IA).
///
/// L'app n'embarque aucune clé de service : chaque appel porte le jeton
/// d'identité Firebase de l'utilisateur et un jeton App Check, vérifiés par le
/// serveur qui, lui seul, détient les clés des modèles.
///
/// Par défaut, l'app vise le back-end de production. Pour viser un autre
/// serveur (local, préproduction) :
/// `--dart-define=NKULSANTE_API_URL=https://admin.example/api/v1`
abstract final class NkulSanteApi {
  static const baseUrl = String.fromEnvironment(
    'NKULSANTE_API_URL',
    defaultValue: 'https://nkulsante-169-58-213-192.sslip.io/api/v1',
  );

  /// URL complète d'une route, ou chaîne vide si l'API n'est pas configurée.
  static String endpoint(String path) {
    final base = baseUrl.trim();
    if (base.isEmpty) return '';
    return '${base.endsWith('/') ? base.substring(0, base.length - 1) : base}/$path';
  }

  /// Page publique du site, servi par le même serveur que l'API
  /// (`…/api/v1` → `…/confidentialite`). Chaîne vide si l'API n'est pas
  /// configurée.
  static String sitePage(String path) {
    final base = baseUrl.trim();
    if (base.isEmpty) return '';
    final root = base.replaceFirst(RegExp(r'/api(/v\d+)?/?$'), '');
    return '$root/$path';
  }

  static Future<String?> idToken() async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  static Future<String?> appCheckToken() async {
    try {
      return await FirebaseAppCheck.instance.getToken();
    } catch (_) {
      // Le serveur décide : refus si App Check est imposé, sinon accepté.
      return null;
    }
  }

  /// En-têtes d'authentification, ou `null` si personne n'est connecté.
  static Future<Map<String, String>?> authHeaders({
    TokenProvider? idTokenProvider,
    TokenProvider? appCheckProvider,
  }) async {
    final id = await (idTokenProvider ?? idToken)();
    if (id == null || id.isEmpty) return null;
    final appCheck = await (appCheckProvider ?? appCheckToken)();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $id',
      if (appCheck != null && appCheck.isNotEmpty)
        'X-Firebase-AppCheck': appCheck,
    };
  }
}
