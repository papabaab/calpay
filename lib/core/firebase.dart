import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

// These identifiers name the app, they protect nothing: they can be read in any
// Android app. Access is controlled by Google, from the signing fingerprint.
const firebaseOptions = FirebaseOptions(
  projectId: 'calpaix',
  messagingSenderId: '952348877452',
  apiKey: 'AIzaSyDL95kmThXKxk8LL3d15I20IF2ub8eF5jE',
  appId: kDebugMode
      ? '1:952348877452:android:ca90097ea5a299293bd1a9'
      : '1:952348877452:android:4dca78eaaffbd0253bd1a9',
);
