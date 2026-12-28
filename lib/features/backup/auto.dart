import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/owner_repository.dart' show GoogleAccount;
import '../../core/data/providers.dart';
import '../../core/db/open.dart';
import '../../core/money/period.dart';
import '../access/google.dart' show SignInProblem;
import '../access/lock.dart';
import '../access/setup.dart';
import 'backup.dart';
import 'backup_section.dart' show dataFileProvider;
import 'drive.dart';

final driveProvider = Provider<Drive>((_) => phoneDrive);

/// Not on iPhone yet: Google needs an identifier made for it.
final driveAvailableProvider = Provider((_) => !Platform.isIOS);

/// Days between two automatic backups.
const backupEvery = [1, 7, 30];

/// How many stay in the Drive. The older ones go to its bin.
const backupsKept = 5;

/// How late one may be before the first page says so.
const _lateAfterDays = 7;

/// Null: turned off.
typedef AutoState = ({
  int every,
  Day last,
  bool sending,
  DriveProblem? problem,
});

extension Lateness on AutoState {
  bool isDue(Day today) =>
      // Before: the phone's clock was wrong when the last one was sent.
      today.isBefore(last) || !today.isBefore(last.plusDays(every));

  bool isLate(Day today) =>
      today.isAfter(last.plusDays(every + _lateAfterDays));
}

/// What is kept in the phone's key storage. [sent] holds the IDs of the files
/// this phone has sent, the only ones it may put in the bin.
typedef _Saved = ({int every, Day last, List<String> sent, String password});

Future<_Saved?> _read() async {
  final text = await keyStorage.read(key: autoBackupName);
  if (text == null) return null;
  final all = jsonDecode(text) as Map<String, Object?>;
  return (
    every: all['every'] as int,
    last: Day.parse(all['last'] as String),
    sent: (all['sent'] as List).cast<String>(),
    password: all['password'] as String,
  );
}

Future<void> _write(_Saved saved) => keyStorage.write(
  key: autoBackupName,
  value: jsonEncode({
    'every': saved.every,
    'last': saved.last.iso,
    'sent': saved.sent,
    'password': saved.password,
  }),
);

/// Always from what is kept now: meanwhile the owner may have turned it off, or
/// erased everything, and the password must not come back.
Future<_Saved?> _change({int? every, Day? last, List<String>? sent}) async {
  final now = await _read();
  if (now == null) return null;
  final next = (
    every: every ?? now.every,
    last: last ?? now.last,
    sent: sent ?? now.sent,
    password: now.password,
  );
  await _write(next);
  return next;
}

Directory _workFolder(File data) => Directory('${data.parent.path}/auto');

/// Removes what a stopped automatic backup left behind.
Future<void> cleanAutoBackup(File data) async {
  try {
    await _workFolder(data).delete(recursive: true);
  } on FileSystemException catch (_) {}
}

final autoBackupProvider = AsyncNotifierProvider<AutoBackup, AutoState?>(
  AutoBackup.new,
);

/// Sends a backup to the owner's Google Drive when one is due, while the app is
/// open (architecture 6.6). Nothing works in the background.
class AutoBackup extends AsyncNotifier<AutoState?> {
  Future<void>? _running;

  @override
  Future<AutoState?> build() async => _shown(await _read());

  AutoState? _shown(
    _Saved? saved, {
    bool sending = false,
    DriveProblem? problem,
  }) => saved == null
      ? null
      : (
          every: saved.every,
          last: saved.last,
          sending: sending,
          problem: problem,
        );

  /// Nothing is kept until a first backup is in the Drive: the owner would
  /// believe to be protected. Throws a [DriveProblem].
  Future<void> turnOn(int every, String password) async {
    final today = ref.read(todayProvider);
    final account = await _allow();
    final id = await _send(account.email, password, today);
    if (!ref.mounted) return; // erased meanwhile
    await ref.read(ownerRepositoryProvider).link(account);
    await _write((every: every, last: today, sent: [id], password: password));
    state = AsyncData(_shown(await _read()));
    await ref.read(ownerRepositoryProvider).rememberBackup(today);
  }

  Future<void> setEvery(int every) async {
    final saved = await _change(every: every);
    state = AsyncData(
      _shown(saved, sending: _running != null, problem: state.value?.problem),
    );
    await run();
  }

  /// Forgets the password. The files stay in the Drive.
  Future<void> turnOff() async {
    await keyStorage.delete(key: autoBackupName);
    state = const AsyncData(null);
  }

  /// Forgets the Google account too. The rest of the app needs none.
  Future<void> forgetGoogle() async {
    final google = ref.read(googleProvider);
    final owner = ref.read(ownerRepositoryProvider);
    await turnOff();
    await owner.unlink();
    await leaveGoogle(google);
  }

  /// Sends a backup if one is due. [retry]: the owner asks for it, so Google may
  /// show its screen, and it need not be due.
  Future<void> run({bool retry = false}) =>
      _running ??= _run(retry).whenComplete(() => _running = null);

  Future<void> _run(bool retry) async {
    try {
      final today = ref.read(todayProvider);
      final saved = await _read();
      if (saved == null || !ref.mounted) return;
      if (!retry && !_shown(saved)!.isDue(today)) return;
      state = AsyncData(_shown(saved, sending: true));
      DriveProblem? problem;
      try {
        final owner = ref.read(ownerRepositoryProvider);
        if (retry) await owner.link(await _allow());
        // No account, or one signed out in an old version: asked by [retry].
        final email = (await owner.google())?.email;
        if (email == null) throw DriveProblem.notAllowed;
        final id = await _send(email, saved.password, today);
        await _keep(email, id, today);
      } catch (e) {
        problem = e is DriveProblem ? e : DriveProblem.failed;
      }
      if (!ref.mounted) return;
      state = AsyncData(_shown(await _read(), problem: problem));
    } catch (_) {
      // The phone's key storage did not answer: tried again at the next unlock.
    }
  }

  /// Asks for a Google account the first time, then for access to its Drive.
  Future<GoogleAccount> _allow() async {
    final lock = ref.read(lockProvider.notifier);
    final drive = ref.read(driveProvider);
    final google = ref.read(googleProvider);
    final known = await ref.read(ownerRepositoryProvider).google();
    if (!await google.online()) throw DriveProblem.offline;
    try {
      return await lock.whilePicking(() async {
        final account = known?.email == null ? await google.ask() : known!;
        if (await drive.allow(account.email)) return account;
        throw DriveProblem.notAllowed;
      });
    } on SignInProblem catch (p) {
      throw p == SignInProblem.stopped
          ? DriveProblem.notAllowed
          : DriveProblem.failed;
    }
  }

  Future<String> _send(String? email, String password, Day today) async {
    final drive = ref.read(driveProvider);
    final db = ref.read(databaseProvider);
    final google = ref.read(googleProvider);
    final data = await ref.read(dataFileProvider)();
    if (!await google.online()) throw DriveProblem.offline;
    try {
      // Its own folder: a backup made by hand at the same time cleans the other.
      final folder = await _workFolder(data).create();
      final copy = await createBackup(
        db,
        folder,
        password: password,
        today: today,
      );
      return await drive.send(email, copy, 'Calpay ${today.iso}.calpay');
    } finally {
      await cleanAutoBackup(data);
    }
  }

  Future<void> _keep(String? email, String id, Day today) async {
    final drive = ref.read(driveProvider);
    final owner = ref.read(ownerRepositoryProvider);
    var saved = await _read();
    if (saved == null) return;
    saved = await _change(last: today, sent: [...saved.sent, id]);
    await owner.rememberBackup(today);
    try {
      while (saved != null && saved.sent.length > backupsKept) {
        await drive.discard(email, saved.sent.first);
        saved = await _change(sent: saved.sent.sublist(1));
      }
    } on DriveProblem catch (_) {} // tried again after the next backup
  }
}
