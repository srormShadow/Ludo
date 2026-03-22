import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Unsupported platform');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAqXofnwkhggRmI0K_2dH6o-pTGxSl2Nqc',
    appId: '1:251719627095:android:17621fab7e187cb6e1ce12',
    messagingSenderId: '251719627095',
    projectId: 'ludo-royale-7d33d',
    storageBucket: 'ludo-royale-7d33d.firebasestorage.app',
  );
}
