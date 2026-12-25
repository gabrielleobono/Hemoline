import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nkulsante/features/scan_ai/data/opensource_prescription_scanner.dart';
import 'package:nkulsante/features/scan_ai/data/scan_exception.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.statusCode, {this.body});

  final int statusCode;
  final String? body;
  http.Request? lastRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastRequest = request as http.Request;
    final responseBody = body ?? '';
    return http.StreamedResponse(
      Stream.value(utf8.encode(responseBody)),
      statusCode,
      headers: const {'content-type': 'application/json'},
    );
  }
}

Future<String?> _idToken() async => 'firebase-id-token';
Future<String?> _appCheck() async => 'app-check-token';

void main() {
  late File imageFile;

  setUp(() async {
    imageFile = File(
      '${Directory.systemTemp.path}/nkulsante_scan_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
    )..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() async {
    if (await imageFile.exists()) await imageFile.delete();
  });

  test(
    'ne simule aucun résultat lorsque le service est mal configuré',
    () async {
      final scanner = OpenSourcePrescriptionScanner(
        endpoint: '',
        idToken: _idToken,
      );

      expect(
        () => scanner.scan(imageFile),
        throwsA(
          isA<ScanException>().having(
            (error) => error.message,
            'message',
            contains('pas configuré'),
          ),
        ),
      );
    },
  );

  test('analyse une réponse valide du proxy', () async {
    final scanner = OpenSourcePrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      idToken: _idToken,
      appCheckToken: _appCheck,
      client: _FakeClient(
        200,
        body:
            '{"choices":[{"message":{"content":"{\\"medicines\\":[{\\"name\\":\\"Paracétamol\\",\\"dosage\\":\\"500 mg\\"}],\\"confidence\\":0.91}"}}]}',
      ),
    );

    final result = await scanner.scan(imageFile);

    expect(result.medicines.single.name, 'Paracétamol');
    expect(result.medicines.single.dosage, '500 mg');
    expect(result.confidence, 0.91);
  });

  test('retourne un message adapté au quota du service', () async {
    final scanner = OpenSourcePrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      idToken: _idToken,
      appCheckToken: _appCheck,
      client: _FakeClient(429),
    );

    expect(
      () => scanner.scan(imageFile),
      throwsA(
        isA<ScanException>().having(
          (error) => error.message,
          'message',
          contains('momentanément chargé'),
        ),
      ),
    );
  });

  test('envoie la photo au proxy avec les jetons Firebase, sans clé', () async {
    final client = _FakeClient(
      200,
      body:
          '{"choices":[{"message":{"content":"{\\"medicines\\":[{\\"name\\":\\"Amoxicilline\\"}],\\"confidence\\":0.8}"}}]}',
    );
    final scanner = OpenSourcePrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      idToken: _idToken,
      appCheckToken: _appCheck,
      client: client,
    );

    await scanner.scan(imageFile);

    final request = client.lastRequest!;
    expect(request.headers['Authorization'], 'Bearer firebase-id-token');
    expect(request.headers['X-Firebase-AppCheck'], 'app-check-token');
    final sent = jsonDecode(request.body) as Map<String, dynamic>;
    expect(sent.keys, unorderedEquals(['image', 'mimeType']));
    expect(sent['image'], base64Encode([1, 2, 3]));
    expect(sent['mimeType'], 'image/jpeg');
  });

  test('exige une session Firebase', () async {
    final scanner = OpenSourcePrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      idToken: () async => null,
      client: _FakeClient(200),
    );

    expect(
      () => scanner.scan(imageFile),
      throwsA(
        isA<ScanException>().having(
          (error) => error.message,
          'message',
          contains('Connectez-vous'),
        ),
      ),
    );
  });

  test('explique un refus App Check (version non officielle)', () async {
    final scanner = OpenSourcePrescriptionScanner(
      endpoint: 'https://proxy.example/scan',
      idToken: _idToken,
      client: _FakeClient(403),
    );

    expect(
      () => scanner.scan(imageFile),
      throwsA(
        isA<ScanException>().having(
          (error) => error.message,
          'message',
          contains('Play Store'),
        ),
      ),
    );
  });
}
