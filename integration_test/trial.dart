// Not a test: a small app for checks that need a real Android process. It uses
// its own database file and never touches the owner's data. Run with
//   flutter build apk --profile -t integration_test/trial.dart
//   adb shell am start -n <app>/<activity>, again after each kill
// Results are printed in the Android log.
// ignore_for_file: avoid_print
import 'dart:io';

import 'package:calpay/app/app.dart';
import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/providers.dart';
import 'package:calpay/features/access/setup.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/access/lock.dart';
import 'package:calpay/features/backup/backup.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

const _speed = bool.fromEnvironment('SPEED');
const _restore = bool.fromEnvironment('RESTORE');

Future<AppDatabase> _open(String name) async {
  final dir = await getApplicationSupportDirectory();
  return openAppDatabase(
    File('${dir.path}/$name'),
    onFirstOpen: (db) => addStarterData(
      db,
      lookupAppLocalizations(const Locale('fr')),
      sampleAccounts: true,
    ),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await (_speed
        ? _measure()
        : _restore
        ? _restoreUntilKilled()
        : _saveUntilKilled());
  } catch (e, s) {
    print('TRIAL failed $e $s');
  }
}

/// QS-02: counts what is incomplete, then saves again until it is killed.
Future<void> _saveUntilKilled() async {
  final db = await _open('trial_kill.sqlite');
  Future<int> count(String sql) async =>
      (await db.customSelect(sql).getSingle()).read<int>('n');
  final total = await count('SELECT count(*) AS n FROM entries');
  final badSplits = await count('''
    SELECT count(*) AS n FROM entries e WHERE e.deleted_at IS NULL
      AND e.kind IN ('income', 'expense')
      AND e.amount <> (SELECT coalesce(sum(amount), 0) FROM entry_splits s
                       WHERE s.entry_id = e.id AND s.deleted_at IS NULL)''');
  final badFees = await count('''
    SELECT count(*) AS n FROM entries t WHERE t.kind = 'transfer'
      AND NOT EXISTS (SELECT 1 FROM entries f WHERE f.fee_of_id = t.id
        AND f.amount = t.amount AND f.account_id = t.account_id
        AND (f.deleted_at IS NULL) = (t.deleted_at IS NULL))''');
  final check = (await db.customSelect('PRAGMA integrity_check').get()).single
      .read<String>('integrity_check');
  print(
    'TRIAL start: $total entries, $badSplits bad splits, $badFees bad fees, '
    'integrity $check',
  );

  final entries = EntryRepository(db);
  final accounts = await entries.watchAccountNames().first;
  final today = Day.of(DateTime.now());
  for (var i = 1; ; i++) {
    final transfer = await entries.save(
      EntryDraft(
        kind: EntryKind.transfer,
        accountId: accounts[0].id,
        toAccountId: accounts[1].id,
        amount: i,
        fee: i, // the same amount, so the check above can compare
        occurredOn: today,
      ),
    );
    final split = EntryDraft(
      kind: EntryKind.expense,
      accountId: accounts[0].id,
      amount: 10 * i,
      splits: [for (var p = 0; p < 10; p++) (categoryId: null, amount: i)],
      occurredOn: today,
    );
    final id = await entries.save(split);
    await entries.save(split, id: id); // an edit replaces the ten parts
    if (i.isEven) {
      await entries.delete(transfer);
      await entries.restore(transfer);
    }
    if (i == 5) print('TRIAL saving');
  }
}

/// QS-05: checks the data, then restores again and again until it is killed.
/// The backup holds 300 entries. One is added after each restore, so 300 and
/// 301 are the only two right answers.
Future<void> _restoreUntilKilled() async {
  final support = await getApplicationSupportDirectory();
  final dir = await Directory(
    '${support.path}/trial_restore',
  ).create(recursive: true);
  final data = File('${dir.path}/calpay.db');
  final kept = File('${dir.path}/kept.calpay');
  final left = [for (final f in dir.listSync()) f.uri.pathSegments.last];
  await cleanBackupFiles(dir);
  var db = await _open('trial_restore/calpay.db');
  final entries = EntryRepository(db);
  final account = (await entries.watchAccountNames().first).first.id;
  final today = Day.of(DateTime.now());
  final one = EntryDraft(
    kind: EntryKind.expense,
    accountId: account,
    amount: 100,
    occurredOn: today,
  );
  if (!await kept.exists()) {
    await db.transaction(() async {
      for (var i = 0; i < 300; i++) {
        await entries.save(one);
      }
    });
    final file = await createBackup(
      db,
      dir,
      password: 'essai essai',
      today: today,
    );
    await file.rename(kept.path);
  }
  Future<int> count() async =>
      (await db.customSelect('SELECT count(*) AS n FROM entries').getSingle())
          .read<int>('n');
  final check = (await db.customSelect('PRAGMA integrity_check').get()).single
      .read<String>('integrity_check');
  print('TRIAL start: ${await count()} entries, integrity $check, left $left');
  for (var i = 1; ; i++) {
    final file = await prepareRestore(
      kept,
      dir,
      password: 'essai essai',
      google: (id: 'x', email: null),
    );
    await db.close();
    await replaceData(file, data);
    db = await _open('trial_restore/calpay.db');
    if (await count() != 300) print('TRIAL wrong after a restore');
    await EntryRepository(db).save(one);
    print('TRIAL restored $i');
  }
}

/// QS-08: the month with 10 000 entries, then the list.
Future<void> _measure() async {
  final db = await _open('trial_speed.sqlite');
  final entries = EntryRepository(db);
  final today = Day.of(DateTime.now());
  final accounts = AccountRepository(db);
  final month = Period.containing(PeriodKind.month, today);
  final done = await db
      .customSelect('SELECT count(*) AS n FROM entries')
      .getSingle();
  if (done.read<int>('n') < 10000) {
    print('TRIAL filling');
    final names = await entries.watchExpenseCategoryNames().first;
    final all = await accounts.watchAll().first;
    await db.transaction(() async {
      for (var i = 0; i < 10000; i++) {
        await entries.save(
          EntryDraft(
            kind: i % 10 == 0 ? EntryKind.income : EntryKind.expense,
            accountId: all[i % 3].id,
            amount: 1000 + i,
            // All in this month: the hardest case for the month view.
            occurredOn: month.first.plusDays(i % today.day),
            note: 'Essai $i',
            splits: [
              (
                categoryId: i % 10 == 0 ? null : names[i % names.length].id,
                amount: 1000 + i,
              ),
            ],
          ),
        );
      }
    });
  }
  Future<void> time(String what, Future<Object?> Function() run) async {
    final watch = Stopwatch()..start();
    await run();
    print('TRIAL $what: ${watch.elapsedMilliseconds} ms');
  }

  await time('days', () => entries.watchDays(month).first);
  await time('categories', () => entries.watchCategoryTotals(month).first);
  await time('200 lines', () => entries.watchLines(month, limit: 200).first);
  await time(
    '10 000 lines',
    () => entries.watchLines(month, limit: 10000).first,
  );
  await time('balances', () => accounts.watchAll().first);

  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      setupAtStartProvider.overrideWithValue(SetupStep.done),
    ],
  );
  final watch = Stopwatch();
  var shown = false;
  container
    ..listen(lockProvider, (_, locked) => locked ? null : watch.start())
    ..listen(todayProvider, (_, _) {});
  runApp(
    UncontrolledProviderScope(container: container, child: const CalpayApp()),
  );
  // Invented data only: opens by itself, as if a finger had just been accepted.
  Future.delayed(
    const Duration(seconds: 6),
    container.read(lockProvider.notifier).openUnprotected,
  );
  final frames = <int>[];
  // Checked at each frame: a release build reports timings once a second only.
  WidgetsBinding.instance.addPersistentFrameCallback((_) {
    if (!shown &&
        watch.isRunning &&
        find(WidgetsBinding.instance.rootElement!, '\u00a0%')) {
      shown = true;
      print('TRIAL month on screen: ${watch.elapsedMilliseconds} ms');
    }
  });
  WidgetsBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      frames.add(t.totalSpan.inMilliseconds);
    }
    if (frames.length >= 120) {
      frames.sort();
      print(
        'TRIAL 120 frames: median ${frames[60]} ms, 9 in 10 under '
        '${frames[108]} ms, worst ${frames.last} ms',
      );
      frames.clear();
    }
  });
}

/// True when a text containing [text] is in the tree.
bool find(Element element, String text) {
  var found = false;
  void visit(Element e) {
    if (found) return;
    final w = e.widget;
    if (w is Text && (w.data ?? '').contains(text)) {
      found = true;
      return;
    }
    e.visitChildren(visit);
  }

  visit(element);
  return found;
}
