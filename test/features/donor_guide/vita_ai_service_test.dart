import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vitallink/features/donor_guide/data/vita_ai_service.dart';

void main() {
  Future<String?> idToken() async => 'firebase-id-token';

  test(
    "n'envoie que le type de réaction, jamais de prompt ni de clé",
    () async {
      late http.Request sent;
      final service = VitaAiService(
        endpoint: 'https://proxy.example/vita',
        idToken: idToken,
        appCheckToken: () async => null,
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode({'text': 'Merci, on continue !'}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final text = await service.ackFor(question: 'Q ?', answer: 'Oui');

      expect(text, 'Merci, on continue !');
      expect(sent.headers['Authorization'], 'Bearer firebase-id-token');
      expect(jsonDecode(sent.body), {
        'kind': 'ack',
        'question': 'Q ?',
        'answer': 'Oui',
      });
    },
  );

  test('repli local (null) si le proxy ne répond pas de phrase', () async {
    final service = VitaAiService(
      endpoint: 'https://proxy.example/vita',
      idToken: idToken,
      appCheckToken: () async => null,
      client: MockClient((_) async => http.Response('', 204)),
    );

    expect(await service.greeting(), isNull);
  });

  test('repli local (null) sans utilisateur connecté', () async {
    final service = VitaAiService(
      endpoint: 'https://proxy.example/vita',
      idToken: () async => null,
      client: MockClient((_) async => fail('aucune requête attendue')),
    );

    expect(await service.greeting(), isNull);
  });
}
