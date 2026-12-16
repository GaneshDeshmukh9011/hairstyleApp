import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Only Android is supported.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBGWx_UA4h95KSMxakNie7DGR9XFTrG2ZE',
    appId: '1:96882751234:android:dda9191d8747e54a5d341b',
    messagingSenderId: '96882751234',
    projectId: 'trimpro-saas',
    storageBucket: 'trimpro-saas.firebasestorage.app',
  );
}
