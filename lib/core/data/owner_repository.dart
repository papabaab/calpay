import 'package:drift/drift.dart' show Variable;

import '../db/database.dart';
import '../money/period.dart';

/// What is left to do before the app can be used.
enum SetupStep { signIn, signedOut, firstAccounts, done }

/// [email] is missing for a phone linked before it was kept.
typedef GoogleAccount = ({String id, String? email});

class OwnerRepository {
  OwnerRepository(this._db);
  final AppDatabase _db;

  static const googleIdKey = 'google_id';
  static const lastBackupKey = 'last_backup';
  static const _emailKey = 'google_email';
  static const _signedOutKey = 'signed_out';
  static const _languageKey = 'language';
  static const _lockKey = 'lock_minutes';
  static const _askedKey = 'reminders_asked';
  static const _aiKey = 'ai_agreed';

  /// About this phone, not about the data: never in a backup.
  static const phoneOnlyKeys = [
    googleIdKey,
    _emailKey,
    _signedOutKey,
    _askedKey,
    _aiKey,
  ];

  /// Decided from this phone's data only. An expired Google session therefore
  /// never blocks the app (architecture 6.7).
  Future<SetupStep> nextStep() async {
    final row = await _db.customSelect('''
      SELECT EXISTS(SELECT 1 FROM settings WHERE key = '$googleIdKey') AS linked,
        EXISTS(SELECT 1 FROM settings WHERE key = '$_signedOutKey') AS out,
        EXISTS(SELECT 1 FROM accounts WHERE deleted_at IS NULL) AS accounts
      ''').getSingle();
    if (!row.read<bool>('linked')) return SetupStep.signIn;
    if (row.read<bool>('out')) return SetupStep.signedOut;
    return row.read<bool>('accounts')
        ? SetupStep.done
        : SetupStep.firstAccounts;
  }

  /// Ties the data to a Google account. The email is kept on this phone only,
  /// so that the owner knows which account to come back with.
  Future<void> link(GoogleAccount account) => _db.transaction(() async {
    await _set(googleIdKey, account.id);
    await _remove(_signedOutKey);
    final email = account.email;
    await (email == null ? _remove(_emailKey) : _set(_emailKey, email));
  });

  /// Still known after a sign-out: only this account can come back.
  Future<GoogleAccount?> google() async {
    final id = await _get(googleIdKey);
    return id == null ? null : (id: id, email: await _get(_emailKey));
  }

  Future<void> signOut() => _set(_signedOutKey, '1');

  /// Null: the phone's language.
  Future<String?> language() => _get(_languageKey);
  Future<void> setLanguage(String code) => _set(_languageKey, code);

  /// Minutes out of sight before the app locks. Null: never chosen.
  Future<int?> lockDelay() async => int.tryParse(await _get(_lockKey) ?? '');
  Future<void> setLockDelay(int minutes) => _set(_lockKey, '$minutes');

  /// True the first time only: Android's question about notifications is asked
  /// once.
  Future<bool> mayAskForReminders() => _db.transaction(() async {
    if (await _get(_askedKey) != null) return false;
    await _set(_askedKey, '1');
    return true;
  });

  /// Whether the owner agreed to send to the AI what its notice lists. Asked
  /// again on another phone.
  Stream<bool> watchAi() => _db
      .customSelect(
        "SELECT EXISTS(SELECT 1 FROM settings WHERE key = '$_aiKey') AS yes",
        readsFrom: {_db.settings},
      )
      .watchSingle()
      .map((row) => row.read<bool>('yes'));

  Future<bool> aiAgreed() async => await _get(_aiKey) != null;

  Future<void> setAi(bool agreed) =>
      agreed ? _set(_aiKey, '1') : _remove(_aiKey);

  Future<void> rememberBackup(Day day) => _set(lastBackupKey, day.iso);

  /// [last] backup, and the day the first account was created.
  Stream<({Day? last, Day? since})> watchBackup() => _db
      .customSelect(
        '''
        SELECT (SELECT value FROM settings WHERE key = '$lastBackupKey') AS last,
          (SELECT min(created_at) FROM accounts) AS since''',
        readsFrom: {_db.settings, _db.accounts},
      )
      .watchSingle()
      .map((row) {
        final last = row.readNullable<String>('last');
        final since = row.readNullable<DateTime>('since');
        return (
          last: last == null ? null : Day.parse(last),
          since: since == null ? null : Day.of(since.toLocal()),
        );
      });

  Future<String?> _get(String key) => _db
      .customSelect(
        'SELECT value FROM settings WHERE key = ?',
        variables: [Variable(key)],
      )
      .map((row) => row.read<String>('value'))
      .getSingleOrNull();

  Future<void> _remove(String key) =>
      (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();

  Future<void> _set(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
