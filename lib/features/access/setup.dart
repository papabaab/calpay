import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/owner_repository.dart';
import '../../core/data/providers.dart';
import 'google.dart';
import 'lock.dart';

/// Read with the database, before the first screen.
final setupAtStartProvider = Provider<SetupStep>(
  (_) => throw StateError('The database is not open yet'),
);

final googleProvider = Provider<Google>((_) => phoneGoogle);

final setupProvider = NotifierProvider<Setup, SetupStep>(Setup.new);

class Setup extends Notifier<SetupStep> {
  @override
  SetupStep build() => ref.watch(setupAtStartProvider);

  /// Throws a [SignInProblem]. Data already on the phone stays locked, and
  /// only opens to the account it belongs to.
  Future<void> signIn() async {
    final account = await ref.read(googleProvider).ask();
    final owner = ref.read(ownerRepositoryProvider);
    final known = await owner.google();
    if (known != null && known.id != account.id) {
      await leaveGoogle();
      throw SignInProblem.otherAccount;
    }
    await owner.link(account);
    state = await owner.nextStep();
  }

  /// Closes the app until the next sign-in. The data stays.
  Future<void> signOut() async {
    final owner = ref.read(ownerRepositoryProvider);
    await leaveGoogle();
    await owner.signOut();
    state = SetupStep.signedOut;
    // Signing in again must not open the data by itself.
    ref.read(lockProvider.notifier).lock();
  }

  /// What counts is on this phone, so Google can neither stop nor delay it.
  /// Waited for, or it could undo a sign-in made right after.
  Future<void> leaveGoogle() async {
    try {
      await ref
          .read(googleProvider)
          .leave()
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  /// Opens the app without asking for a fingerprint: it only holds what the
  /// owner has just typed.
  void accountsCreated() {
    ref.read(lockProvider.notifier).openUnprotected();
    state = SetupStep.done;
  }
}
