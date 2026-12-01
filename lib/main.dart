// Import all necessary Flutter packages
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:carris_motorista/api/api_constants.dart';
import 'package:carris_motorista/app_navigator.dart';
import 'package:carris_motorista/firebase_options.dart';
import 'package:carris_motorista/services/campos_app_link_service.dart';
import 'package:carris_motorista/services/preferences_service.dart';
import 'package:carris_motorista/services/push_notification_service.dart';
import 'package:carris_motorista/splash_screen.dart';

// Main function to run the app
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ApiConstants.validate();

  await CamposAppLinkService.captureInitialUri();

  final firebaseReady = DefaultFirebaseOptions.configurationLooksComplete;
  if (firebaseReady) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } else {
    debugPrint(
      '[Push] Firebase em modo desligado (config em falta). '
      'Inbox e API mantêm-se; execute `flutterfire configure` quando tiver projeto.',
    );
  }

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final preferencesService = PreferencesService();
  await preferencesService.init();

  if (firebaseReady) {
    await PushNotificationService.firebaseInitializeAttempt();
    await PushNotificationService.bootstrapMessagingLayer();
  }

  // Configuração para evitar problemas com eventos de mouse
  FlutterError.onError = (FlutterErrorDetails details) {
    if (details.exception.toString().contains('mouse_tracker.dart')) {
      // Ignorar erros relacionados ao rastreamento do mouse
      return;
    }
    FlutterError.presentError(details);
  };

  runApp(MyApp(preferencesService: preferencesService));
  CamposAppLinkService.listenIncomingLinks();
}

// MyApp widget (stateful) to set up the app
class MyApp extends StatelessWidget {
  final PreferencesService preferencesService;

  const MyApp({Key? key, required this.preferencesService}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: 'Carris Motorista',
      debugShowCheckedModeBanner: false,
      // Configurações de localização
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [
        Locale('pt', 'BR'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Desabilita o comportamento de arrastar/hover do mouse que causa problemas
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
        },
      ),
      theme: ThemeData(
        primarySwatch: Colors.blue,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        inputDecorationTheme: InputDecorationTheme(
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.black, width: 2),
          ),
        ),
      ),
      home: SplashScreen(preferencesService: preferencesService),
    );
  }
}
