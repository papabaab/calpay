/// Calpay does not use Google on iPhone yet, and the real package cannot be
/// built next to Firebase: they want different versions of the same library
/// (gtm-session-fetcher). Remove this one, and its override in pubspec.yaml,
/// when Google Drive comes to iPhone.
class GoogleSignInIOS {
  static void registerWith() {}
}
