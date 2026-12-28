import 'dart:async';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../../core/data/owner_repository.dart' show GoogleAccount;

enum SignInProblem implements Exception { stopped, failed }

/// Everything the app asks of Google. Replaced in tests, which have no account.
typedef Google = ({
  Future<GoogleAccount> Function() ask,
  Future<void> Function() leave,
  Future<bool> Function() online,
});
const Google phoneGoogle = (ask: _ask, leave: _leave, online: _online);

const _webClientId =
    '952348877452-2artf28ompnjvhphtm824j43ddn3qjaj.apps.googleusercontent.com';

/// Started when Google is needed and never at launch, which stays fast and
/// offline. Must run only once.
final _ready = GoogleSignIn.instance.initialize(serverClientId: _webClientId);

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
  await GoogleSignIn.instance.signOut();
}

/// Lets the owner choose a Google account. Throws a [SignInProblem].
Future<GoogleAccount> _ask() async {
  try {
    await _ready;
    final account = await GoogleSignIn.instance.authenticate();
    return (id: account.id, email: account.email);
  } on GoogleSignInException catch (e) {
    // "canceled" can also hide a wrong setup, so the text never says who stopped.
    throw e.code == GoogleSignInExceptionCode.canceled
        ? SignInProblem.stopped
        : SignInProblem.failed;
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
