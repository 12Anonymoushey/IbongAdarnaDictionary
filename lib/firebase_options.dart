import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return android;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDrALbM_Ytg8mt1iNKVBqmaGHwYhDMLgfc',
    appId: '1:505531100871:web:313b2bdc3aefaec176d8e2',
    messagingSenderId: '505531100871',
    projectId: 'talaadarna-admin',
    authDomain: 'talaadarna-admin.firebaseapp.com',
    storageBucket: 'talaadarna-admin.firebasestorage.app',
    measurementId: 'G-ETFFHP551Z',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDrALbM_Ytg8mt1iNKVBqmaGHwYhDMLgfc',
    appId: '1:505531100871:web:313b2bdc3aefaec176d8e2',
    messagingSenderId: '505531100871',
    projectId: 'talaadarna-admin',
    storageBucket: 'talaadarna-admin.firebasestorage.app',
  );
}
