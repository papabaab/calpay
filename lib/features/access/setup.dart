import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/owner_repository.dart';
import 'google.dart';
import 'lock.dart';

/// Read with the database, before the first screen.
final setupAtStartProvider = Provider<SetupStep>(
  (_) => throw StateError('The database is not open yet'),
);

final googleProvider = Provider<Google>((_) => phoneGoogle);

/// What counts is on this phone, so Google can neither stop nor delay it.
Future<void> leaveGoogle(Google google) async {
  try {
    await google.leave().timeout(const Duration(seconds: 5));
  } catch (_) {}
}

final setupProvider = NotifierProvider<Setup, SetupStep>(Setup.new);

class Setup extends Notifier<SetupStep> {
  @override
  SetupStep build() => ref.watch(setupAtStartProvider);

  void begin() => state = SetupStep.firstAccounts;

  /// Opens the app without asking for a fingerprint: it only holds what the
  /// owner has just typed.
  void accountsCreated() {
    ref.read(lockProvider.notifier).openUnprotected();
    state = SetupStep.done;
  }
}
