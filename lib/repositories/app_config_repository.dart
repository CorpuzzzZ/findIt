import 'package:firebase_core/firebase_core.dart';

/// Repository for Firebase initialization/environment state.
/// Keeps `firebase_core` out of UI screens and widgets.
class AppConfigRepository {
  const AppConfigRepository();

  bool get isFirebaseReady => Firebase.apps.isNotEmpty;
}
