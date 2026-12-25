import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/api/nkulsante_api.dart';
import '../domain/prescription_scan.dart';
import '../domain/prescription_scanner.dart';
import 'scan_exception.dart';

/// Scanner d'ordonnances via le proxy du back-office NkulSanté.
///
/// L'app n'embarque aucune clé : elle envoie la photo au proxy
/// (`POST /api/v1/scan`) avec le jeton Firebase de l'utilisateur et un jeton
/// App Check. Seul le serveur connaît l'adresse et la clé du modèle de vision
/// open source (Ollama, vLLM…), ainsi que le prompt. La réponse garde le
/// format Chat Completions (`choices[0].message.content`).
class OpenSourcePrescriptionScanner implements PrescriptionScanner {
  final http.Client _client;
  final String _endpoint;
  final TokenProvider _idToken;
  final TokenProvider _appCheckToken;

  static const Duration _requestTimeout = Duration(seconds: 75);

  OpenSourcePrescriptionScanner({
    http.Client? client,
    String? endpoint,
    TokenProvider? idToken,
    TokenProvider? appCheckToken,
  }) : _client = client ?? http.Client(),
       _endpoint = endpoint ?? NkulSanteApi.endpoint('scan'),
       _idToken = idToken ?? NkulSanteApi.idToken,
       _appCheckToken = appCheckToken ?? NkulSanteApi.appCheckToken;

  @override
  Future<PrescriptionScan> scan(File imageFile) async {
    if (_endpoint.trim().isEmpty) {
      throw const ScanException(
        'Le service de scan open source n’est pas configuré. Réessayez plus tard.',
      );
    }

    if (!await imageFile.exists()) {
      throw const ScanException(
        'La photo sélectionnée est introuvable. Reprenez la photo de l’ordonnance.',
      );
    }

    final bytes = await imageFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const ScanException(
        'La photo sélectionnée est vide. Reprenez la photo de l’ordonnance.',
      );
    }

    final headers = await NkulSanteApi.authHeaders(
      idTokenProvider: _idToken,
      appCheckProvider: _appCheckToken,
    );
    if (headers == null) {
      throw const ScanException('Connectez-vous pour analyser une ordonnance.');
    }

    final body = jsonEncode({
      'image': base64Encode(bytes),
      'mimeType': _mimeType(imageFile.path),
    });

    try {
      final response = await _client
          .post(Uri.parse(_endpoint), headers: headers, body: body)
          .timeout(_requestTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _exceptionForStatus(response.statusCode);
      }

      return _parseResponse(response.bodyBytes);
    } on ScanException {
      rethrow;
    } on TimeoutException {
      throw const ScanException(
        'Le service de scan met trop de temps à répondre. Vérifiez votre connexion puis réessayez.',
      );
    } on SocketException {
      throw const ScanException(
        'Connexion impossible. Vérifiez votre connexion Internet puis réessayez.',
      );
    } on http.ClientException {
      throw const ScanException(
        'Connexion impossible au service de scan. Réessayez dans quelques instants.',
      );
    } on FormatException {
      throw const ScanException(
        'Le service de scan a renvoyé une réponse illisible. Réessayez avec une photo plus nette.',
      );
    } catch (_) {
      throw const ScanException(
        'Une erreur est survenue pendant l’analyse. Réessayez dans quelques instants.',
      );
    }
  }

  ScanException _exceptionForStatus(int statusCode) {
    switch (statusCode) {
      case 401:
        return const ScanException(
          'Votre session a expiré. Reconnectez-vous puis réessayez.',
        );
      case 403:
        return const ScanException(
          'Cette version de l’application n’est pas autorisée à utiliser le scan. '
          'Mettez-la à jour depuis le Play Store.',
        );
      case 413:
        return const ScanException(
          'La photo est trop lourde. Reprenez-la en cadrant seulement l’ordonnance.',
        );
      case 408:
      case 504:
        return const ScanException(
          'Le service de scan n’a pas répondu à temps. Réessayez.',
        );
      case 429:
        return const ScanException(
          'Le service de scan est momentanément chargé. Attendez un peu puis réessayez.',
        );
      case 422:
        return const ScanException(
          'Format de photo non pris en charge. Utilisez une photo JPEG ou PNG.',
        );
      case 500:
      case 502:
      case 503:
        return const ScanException(
          'Le service de scan est momentanément indisponible. Réessayez plus tard.',
        );
      default:
        return const ScanException(
          'Le service de scan a rencontré un problème. Réessayez plus tard.',
        );
    }
  }

  PrescriptionScan _parseResponse(List<int> responseBytes) {
    final data = jsonDecode(utf8.decode(responseBytes));
    final content = data['choices']?[0]?['message']?['content'];
    if (content is! String || content.trim().isEmpty) {
      throw const ScanException(
        'Aucun médicament n’a pu être identifié. Utilisez une photo nette et bien éclairée.',
      );
    }

    var cleanJson = content.trim();
    if (cleanJson.startsWith('```json')) cleanJson = cleanJson.substring(7);
    if (cleanJson.startsWith('```')) cleanJson = cleanJson.substring(3);
    if (cleanJson.endsWith('```')) {
      cleanJson = cleanJson.substring(0, cleanJson.length - 3);
    }

    final parsed = jsonDecode(cleanJson.trim());
    if (parsed is! Map<String, dynamic>) {
      throw const ScanException(
        'La réponse du scan est invalide. Réessayez avec une photo plus nette.',
      );
    }

    final rawMedicines = parsed['medicines'];
    if (rawMedicines is! List) {
      throw const ScanException(
        'Aucun médicament n’a pu être identifié. Vérifiez la photo de l’ordonnance.',
      );
    }

    final medicines = rawMedicines
        .whereType<Map>()
        .map(
          (medicine) => ScannedMedicine(
            name: _requiredString(medicine['name']),
            dosage: _optionalString(medicine['dosage']),
            packaging: _optionalString(medicine['packaging']),
          ),
        )
        .where((medicine) => medicine.name.isNotEmpty)
        .toList();

    if (medicines.isEmpty) {
      throw const ScanException(
        'Aucun médicament n’a pu être identifié. Vérifiez la photo de l’ordonnance.',
      );
    }

    final rawConfidence = parsed['confidence'];
    final confidence = rawConfidence is num
        ? rawConfidence.toDouble().clamp(0.0, 1.0).toDouble()
        : 0.0;

    return PrescriptionScan(medicines: medicines, confidence: confidence);
  }

  String _requiredString(Object? value) {
    return value is String ? value.trim() : '';
  }

  String? _optionalString(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  String _mimeType(String path) {
    switch (path.toLowerCase().split('.').last) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
      case 'heif':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }
}
