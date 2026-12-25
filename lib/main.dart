import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/router/app_router.dart';
import 'core/services/app_prefs.dart';
import 'core/services/firestore_offline_config.dart';
import 'core/services/local_notifications_service.dart';
import 'core/services/push_notifications_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // App Check : prouve aux serveurs (proxy du scanner, puis Firestore une fois
  // l'application forcée dans la console) que l'appel vient de la vraie app.
  // En debug, le jeton de debug affiché dans les logs est à enregistrer dans
  // Console Firebase → App Check → Gérer les jetons de débogage.
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kReleaseMode
        ? const AndroidPlayIntegrityProvider()
        : const AndroidDebugProvider(),
    providerApple: kReleaseMode
        ? const AppleAppAttestWithDeviceCheckFallbackProvider()
        : const AppleDebugProvider(),
  );
  // Crashlytics : remonte les plantages des utilisateurs (release seulement,
  // pour ne pas polluer le tableau de bord avec les essais de développement).
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
    kReleaseMode,
  );
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  await AppPrefs.init();
  // Dates en français (heure et jour des messages).
  await initializeDateFormatting('fr');
  configureFirestoreOfflinePersistence();
  await LocalNotificationsService.initialize();
  // Toucher une notification (push ou locale) ouvre l'alerte ou la
  // conversation concernée.
  void open(String location) => appRouter.push(location);
  LocalNotificationsService.onOpen = open;
  PushNotificationsService.onOpen = open;
  await PushNotificationsService.initialize();
  if (kDebugMode) {
    // Réservé à l'environnement de développement ; jamais actif en release.
    await FirebaseAuth.instance.setSettings(
      appVerificationDisabledForTesting: true,
    );
  }
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'NkulSanté',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
