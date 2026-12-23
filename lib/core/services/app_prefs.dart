import 'package:shared_preferences/shared_preferences.dart';

/// Petites préférences locales de l'appareil (pas de compte nécessaire) :
/// présentation déjà vue, ville choisie par un visiteur sans compte.
abstract final class AppPrefs {
  static SharedPreferences? _prefs;

  static const _onboardingDoneKey = 'onboarding_done';
  static const _guestCountryKey = 'guest_country';
  static const _guestCityKey = 'guest_city';
  static const _tourDoneKey = 'tour_done';

  /// À appeler une fois au démarrage, avant `runApp`.
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static bool get onboardingDone =>
      _prefs?.getBool(_onboardingDoneKey) ?? false;

  static Future<void> setOnboardingDone() async {
    await _prefs?.setBool(_onboardingDoneKey, true);
  }

  /// Tutoriel guidé de l'accueil : montré une seule fois par appareil, à la
  /// première arrivée sur l'accueil (avec ou sans compte).
  static bool get tourDone => _prefs?.getBool(_tourDoneKey) ?? false;

  static Future<void> setTourDone() async {
    await _prefs?.setBool(_tourDoneKey, true);
  }

  static String? get guestCountry => _prefs?.getString(_guestCountryKey);
  static String? get guestCity => _prefs?.getString(_guestCityKey);

  static Future<void> setGuestZone({
    required String country,
    required String city,
  }) async {
    await _prefs?.setString(_guestCountryKey, country);
    await _prefs?.setString(_guestCityKey, city);
  }
}
