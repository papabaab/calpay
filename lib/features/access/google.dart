import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../../core/data/owner_repository.dart' show GoogleAccount;
import '../../core/firebase.dart';

enum SignInProblem implements Exception {
  offline,
  stopped,
  failed,
  otherAccount,
}

/// Everything the app asks of Google. Replaced in tests, which have no account.
typedef Google = ({
  Future<GoogleAccount> Function() ask,
  Future<void> Function() leave,
  Future<bool> Function() online,
});
const Google phoneGoogle = (ask: _ask, leave: _leave, online: _online);

const _webClientId =
    '952348877452-2artf28ompnjvhphtm824j43ddn3qjaj.apps.googleusercontent.com';

/// Started by a sign-in or a sign-out and never at launch, which stays fast and
/// offline. Must run only once.
final _ready = Future.wait([
  Firebase.initializeApp(options: firebaseOptions),
  GoogleSignIn.instance.initialize(serverClientId: _webClientId),
]);

Future<bool> _online() async {
  try {
    await InternetAddress.lookup(
      'accounts.google.com',
    ).timeout(const Duration(seconds: 8));
    return true;
  } catch (_) {
    return false;
  }
}

/// Forgets the account on this phone. Needs no internet.
Future<void> _leave() async {
  await _ready;
  await Future.wait([
    GoogleSignIn.instance.signOut(),
    FirebaseAuth.instance.signOut(),
  ]);
}

/// Asks for a Google account, has Firebase confirm it, and returns it.
/// Throws a [SignInProblem].
Future<GoogleAccount> _ask() async {
  // Without this, Google closes its own window with no explanation.
  if (!await _online()) throw SignInProblem.offline;
  try {
    await _ready;
    final account = await GoogleSignIn.instance.authenticate();
    await FirebaseAuth.instance
        .signInWithCredential(
          GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          ),
        )
        .timeout(const Duration(seconds: 30));
    return (id: account.id, email: account.email);
  } on GoogleSignInException catch (e) {
    // "canceled" can also hide a wrong setup, so the text never says who stopped.
    throw e.code == GoogleSignInExceptionCode.canceled
        ? SignInProblem.stopped
        : SignInProblem.failed;
  } on FirebaseAuthException catch (e) {
    throw e.code == 'network-request-failed'
        ? SignInProblem.offline
        : SignInProblem.failed;
  } on TimeoutException {
    throw SignInProblem.offline;
  } catch (_) {
    throw SignInProblem.failed;
  }
}

/// Only the files that Calpay makes itself, never the rest of the Drive.
const _driveScope = 'https://www.googleapis.com/auth/drive.file';

/// What opens the Drive of [email], or null when its owner has not agreed.
/// Google's own screen only shows when [ask] is true.
///
/// The account is named: with several on the phone, Google would choose.
Future<String?> driveToken(String? email, {required bool ask}) async {
  if (email == null) return null;
  final given = await GoogleSignInPlatform.instance
      .clientAuthorizationTokensForScopes(
        ClientAuthorizationTokensForScopesParameters(
          request: AuthorizationRequestDetails(
            scopes: const [_driveScope],
            userId: null,
            email: email,
            promptIfUnauthorized: ask,
          ),
        ),
      );
  return given?.accessToken;
}

/// Google keeps a token on the phone even once it no longer works.
Future<void> forgetDriveToken(String token) => GoogleSignInPlatform.instance
    .clearAuthorizationToken(ClearAuthorizationTokenParams(accessToken: token));
