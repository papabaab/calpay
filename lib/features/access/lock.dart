import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';

enum UnlockResult { unlocked, refused, noScreenLock }

/// Asks for the fingerprint, the face or the phone's own PIN.
Future<UnlockResult> askPhoneToUnlock(AppLocalizations t) async {
  try {
    final ok = await LocalAuthentication().authenticate(
      localizedReason: t.unlockReason,
      authMessages: [
        AndroidAuthMessages(signInTitle: t.unlockTitle, signInHint: ''),
      ],
      sensitiveTransaction: false, // no extra tap after face unlock
    );
    return ok ? UnlockResult.unlocked : UnlockResult.refused;
  } on LocalAuthException catch (e) {
    // Any other problem keeps the app locked: the owner can try again.
    return e.code == LocalAuthExceptionCode.noCredentialsSet
        ? UnlockResult.noScreenLock
        : UnlockResult.refused;
  }
}

/// Replaced in tests, which have no fingerprint.
final phoneUnlockProvider = Provider((_) => askPhoneToUnlock);

/// True while locked. The app starts locked, and locks again after one minute
/// out of sight (architecture 8.2).
final lockProvider = NotifierProvider<Lock, bool>(Lock.new);

class Lock extends Notifier<bool> {
  static const _limit = Duration(minutes: 1);

  DateTime? _hiddenAt;
  bool _picking = false;

  @override
  bool build() {
    // The hour is compared on return. A timer could stop while the phone
    // sleeps.
    final listener = AppLifecycleListener(
      onHide: () {
        // The result of a picker can come back before onShow, so nothing is
        // noted here rather than ignored there.
        if (!_picking) _hiddenAt = ref.read(clockProvider)();
      },
      onShow: _onShow,
    );
    ref.onDispose(listener.dispose);
    return true;
  }

  void _onShow() {
    final since = _hiddenAt;
    _hiddenAt = null;
    if (since == null) return;
    final away = ref.read(clockProvider)().difference(since);
    // Negative: the phone's clock was changed, so the time away is unknown.
    if (away >= _limit || away.isNegative) state = true;
  }

  /// Time spent in a file or photo picker opened by Calpay does not count as
  /// time away (architecture 8.2).
  Future<T> whilePicking<T>(Future<T> Function() pick) async {
    _picking = true;
    try {
      return await pick();
    } finally {
      _picking = false;
    }
  }

  Future<UnlockResult> unlock(AppLocalizations t) async {
    final result = await ref.read(phoneUnlockProvider)(t);
    if (result == UnlockResult.unlocked) state = false;
    return result;
  }

  void lock() => state = true;

  /// Only for a phone without any screen lock, after the warning, and at the
  /// end of the first launch.
  void openUnprotected() => state = false;
}

/// Asks the phone, or warns when it has no screen lock at all.
Future<void> unlockApp(BuildContext context, WidgetRef ref) async {
  final lock = ref.read(lockProvider.notifier);
  final t = AppLocalizations.of(context);
  if (await lock.unlock(t) != UnlockResult.noScreenLock || !context.mounted) {
    return;
  }
  final open = await showSheet<bool>(
    context,
    (context) => SheetBody(
      title: t.noScreenLockTitle,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.back),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.openAnyway),
        ),
      ],
      children: [Text(t.noScreenLockBody)],
    ),
  );
  if (open ?? false) lock.openUnprotected();
}
