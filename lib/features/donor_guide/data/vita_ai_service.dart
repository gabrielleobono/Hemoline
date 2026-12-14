import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/api/vitallink_api.dart';

/// Donne à Vita des réactions générées par un modèle open source pendant le quiz.
///
/// Passe par le proxy du back-office (`POST /api/v1/vita`) : l'app n'a aucune
/// clé et n'envoie que le type de réaction ; le serveur construit le prompt.
///
/// Ne porte jamais la logique métier : les questions, les seuils et le
/// disclaimer restent fixes et déterministes ailleurs. Retourne toujours
/// `null` si l'API n'est pas configurée, si personne n'est connecté, si le
/// réseau est indisponible ou si la requête échoue — l'appelant bascule alors
/// sur une phrase locale de repli.
class VitaAiService {
  VitaAiService({
    http.Client? client,
    String? endpoint,
    TokenProvider? idToken,
    TokenProvider? appCheckToken,
  }) : _client = client ?? http.Client(),
       _endpoint = endpoint ?? VitalLinkApi.endpoint('vita'),
       _idTokenProvider = idToken,
       _appCheckTokenProvider = appCheckToken;

  final http.Client _client;
  final String _endpoint;
  final TokenProvider? _idTokenProvider;
  final TokenProvider? _appCheckTokenProvider;

  Future<String?> _react(Map<String, String> payload) async {
    if (_endpoint.isEmpty) return null;
    try {
      final headers = await VitalLinkApi.authHeaders(
        idTokenProvider: _idTokenProvider,
        appCheckProvider: _appCheckTokenProvider,
      );
      if (headers == null) return null;

      final response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return null;

      final text =
          (jsonDecode(utf8.decode(response.bodyBytes))['text'] as String?)
              ?.trim();
      return (text == null || text.isEmpty) ? null : text;
    } catch (_) {
      return null;
    }
  }

  Future<String?> greeting() => _react({'kind': 'greeting'});

  Future<String?> ackFor({required String question, required String answer}) =>
      _react({'kind': 'ack', 'question': question, 'answer': answer});
}
