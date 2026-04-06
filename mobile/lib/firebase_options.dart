import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'This app currently supports Android runtime config only.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBmkr-i2TfGSzHkr-wBuk7Sk65aAbBig2k',
    appId: '1:688775162937:android:d57387f6d60fcba29771e8',
    messagingSenderId: '688775162937',
    projectId: 'paddy-leaf-ai-20260405',
    storageBucket: 'paddy-leaf-ai-20260405.firebasestorage.app',
  );
}
