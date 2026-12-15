// File generated for QueueLess Firebase Configuration.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCkLbEX0s5Dy3GJJOCtOsQ_DUD6fwCserc',
    appId: '1:461063174788:web:0c02c5ed395b58b7ee20d1',
    messagingSenderId: '461063174788',
    projectId: 'queueless-77a55',
    authDomain: 'queueless-77a55.firebaseapp.com',
    storageBucket: 'queueless-77a55.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCkLbEX0s5Dy3GJJOCtOsQ_DUD6fwCserc',
    appId: '1:461063174788:android:0c02c5ed395b58b7ee20d1',
    messagingSenderId: '461063174788',
    projectId: 'queueless-77a55',
    storageBucket: 'queueless-77a55.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCkLbEX0s5Dy3GJJOCtOsQ_DUD6fwCserc',
    appId: '1:461063174788:ios:0c02c5ed395b58b7ee20d1',
    messagingSenderId: '461063174788',
    projectId: 'queueless-77a55',
    storageBucket: 'queueless-77a55.appspot.com',
    iosBundleId: 'com.example.queueless',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCkLbEX0s5Dy3GJJOCtOsQ_DUD6fwCserc',
    appId: '1:461063174788:ios:0c02c5ed395b58b7ee20d1',
    messagingSenderId: '461063174788',
    projectId: 'queueless-77a55',
    storageBucket: 'queueless-77a55.appspot.com',
    iosBundleId: 'com.example.queueless',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCkLbEX0s5Dy3GJJOCtOsQ_DUD6fwCserc',
    appId: '1:461063174788:web:0c02c5ed395b58b7ee20d1',
    messagingSenderId: '461063174788',
    projectId: 'queueless-77a55',
    authDomain: 'queueless-77a55.firebaseapp.com',
    storageBucket: 'queueless-77a55.appspot.com',
  );
}
