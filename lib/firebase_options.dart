// Substitua pelos valores do projeto Firebase (FlutterFire: `flutterfire configure`).
// Mantido como placeholder para CI / builds antes da integração final do backend.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  /// `false` enquanto os valores forem placeholders — o app **não** chama
  /// [Firebase.initializeApp] nem regista FCM (evita crash/bloqueio sem projeto real).
  static bool get configurationLooksComplete {
    if (kIsWeb) return false;
    final FirebaseOptions opts;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        opts = android;
        break;
      case TargetPlatform.iOS:
        opts = ios;
        break;
      default:
        return false;
    }
    if (opts.apiKey.isEmpty || opts.apiKey.contains('REPLACE_ME')) {
      return false;
    }
    if (opts.projectId == 'carris-motorista-placeholder') {
      return false;
    }
    return true;
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Firebase web não configurado para este app.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Firebase apenas para Android/iOS neste projeto.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'REPLACE_ME_ANDROID_API_KEY',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'carris-motorista-placeholder',
    storageBucket: 'carris-motorista-placeholder.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'REPLACE_ME_IOS_API_KEY',
    appId: '1:000000000000:ios:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'carris-motorista-placeholder',
    storageBucket: 'carris-motorista-placeholder.appspot.com',
    iosBundleId: 'com.carris.motorista.carrisMotorista',
  );
}
