// Adds past months, without days or accounts, to a copy of a Calpay backup.
//
//   dart run tool/import_history.dart <backup.calpay> <history.json> [accounts.json]
//
// With accounts.json, [{"name", "kind", "balance"}], these accounts replace
// the ones in the backup, and its entries are left out.
//
// The JSON comes from tool/excel_history.py. The backup is never changed: the
// result is a new file next to it, to restore in Calpay. The owner runs this,
// as it asks for the password of the backup.
import 'dart:convert';
import 'dart:io';

import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/category_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

/// The entries need an account and the file does not say which one. This one
/// is archived and ends at zero, so no real balance moves.
const historyAccount = 'Excel history';

/// Names that changed over the years.
const _renamed = {
  'cell phone': 'Phone & Electronics',
  'electricity bill': 'Power & TV',
  'power & electronics': 'Power & TV',
  'taxi/bus': 'Taxi/Bus/Car',
  'rent/mortgage': 'Rent/mortgage/Apt',
  'clothing/shoes': 'Clothing/shoes',
};

class ImportProblem implements Exception {
  const ImportProblem(this.message);
  final String message;
}

typedef HistoryLine = ({Day month, String item, int amount, String detail});

List<HistoryLine> readHistory(String json) => [
  for (final line in jsonDecode(json) as List)
    (
      month: Day.parse('${line['month']}-01'),
      // "Water += Bill" is a typing mistake in the sheet.
      item: (line['item'] as String).replaceFirst('+= ', '').trim(),
      amount: line['amount'] as int,
      detail: line['detail'] as String,
    ),
];

typedef StartAccount = ({String name, AccountKind kind, int openingBalance});

List<StartAccount> readAccounts(String json) => [
  for (final account in jsonDecode(json) as List)
    (
      name: account['name'] as String,
      kind: AccountKind.values.byName(account['kind'] as String),
      openingBalance: account['balance'] as int,
    ),
];

/// Returns the new file.
Future<File> importHistory(
  File backup,
  List<HistoryLine> lines, {
  required String password,
  List<StartAccount>? accounts,
  DateTime Function() clock = DateTime.now,
}) async {
  final name = backup.path.replaceFirst(RegExp(r'\.calpay$'), '');
  final result = File(
    '$name + Excel${accounts == null ? '' : ' + accounts'}.calpay',
  );
  if (result.existsSync()) {
    throw ImportProblem('${result.path} already exists.');
  }
  backup.copySync(result.path);
  try {
    final raw = sqlite3.open(result.path);
    final AppDatabase db;
    try {
      _unlock(raw, password);
      db = AppDatabase(NativeDatabase.opened(raw));
    } catch (_) {
      raw.close();
      rethrow;
    }
    try {
      await db.transaction(() async {
        if (accounts != null) await _startAgain(db, accounts, clock);
        await addHistory(db, lines, clock);
      });
      final check = raw.select('PRAGMA integrity_check').single.values.single;
      if (check != 'ok' || raw.select('PRAGMA foreign_key_check').isNotEmpty) {
        throw const ImportProblem('The new file is damaged.');
      }
    } finally {
      await db.close();
    }
    return result;
  } catch (_) {
    for (final end in ['', '-journal', '-wal', '-shm']) {
      final file = File('${result.path}$end');
      if (file.existsSync()) file.deleteSync();
    }
    rethrow;
  }
}

/// As in lib/features/backup/backup.dart, which needs Flutter.
void _unlock(Database db, String password) {
  if (db.select('PRAGMA cipher').isEmpty) {
    throw const ImportProblem('This SQLite has no encryption.');
  }
  db.execute('PRAGMA kdf_iter = 600000');
  db.execute("PRAGMA key = '${password.replaceAll("'", "''")}'");
  final int version;
  try {
    version = db.userVersion;
  } on SqliteException catch (e) {
    if (e.resultCode != 26) rethrow;
    throw const ImportProblem('Wrong password, or not a Calpay backup.');
  }
  if (version != AppDatabase.currentVersion) {
    throw const ImportProblem('This backup is from another version of Calpay.');
  }
}

/// Categories and settings stay.
Future<void> _startAgain(
  AppDatabase db,
  List<StartAccount> accounts,
  DateTime Function() clock,
) async {
  await db.customStatement('DELETE FROM receipts');
  await db.customStatement('DELETE FROM entry_splits');
  await db.customStatement('DELETE FROM entries');
  await db.customStatement('DELETE FROM accounts');
  await db.customStatement("DELETE FROM settings WHERE key = 'last_account'");
  await AccountRepository(db, clock: clock).createFirst(accounts);
}

Future<void> addHistory(
  AppDatabase db,
  List<HistoryLine> lines,
  DateTime Function() clock,
) async {
  final accounts = AccountRepository(db, clock: clock);
  final entries = EntryRepository(db, clock: clock);
  final now = clock();
  final today = Day.of(now);
  if ((await accounts.watchAll().first).any((a) => a.name == historyAccount)) {
    throw const ImportProblem('This backup already has the Excel history.');
  }
  // Saving an entry changes it, and quick add starts with it.
  final lastAccount = await db
      .customSelect("SELECT value FROM settings WHERE key = 'last_account'")
      .getSingleOrNull();

  await accounts.save(
    name: historyAccount,
    kind: AccountKind.cash,
    openingBalance: lines.fold(0, (sum, line) => sum + line.amount),
    openedOn: lines
        .map((line) => line.month)
        .reduce((a, b) => b.isBefore(a) ? b : a),
    createdAt: now.toUtc(),
  );
  final account = (await accounts.watchAll().first)
      .singleWhere((a) => a.name == historyAccount)
      .id;

  final categories = {
    for (final c in await CategoryRepository(db).watchAll().first)
      if (c.kind == CategoryKind.expense) c.name.toLowerCase(): c.id,
  };
  String nameOf(HistoryLine line) =>
      _renamed[line.item.toLowerCase()] ?? line.item;
  // Quick add lists categories by creation date: the most used come first.
  final uses = <String, int>{};
  for (final line in lines.where((line) => line.amount > 0)) {
    final count = RegExp(r'\d+').allMatches(line.detail).length;
    uses.update(nameOf(line), (n) => n + count, ifAbsent: () => count);
  }
  final names = uses.keys.toList()
    ..sort((a, b) => uses[b]!.compareTo(uses[a]!));
  for (final (i, name) in names.indexed) {
    if (categories.containsKey(name.toLowerCase())) continue;
    await CategoryRepository(
      db,
      clock: () => now.add(Duration(seconds: i)),
    ).add(name, CategoryKind.expense);
  }
  for (final c in await CategoryRepository(db).watchAll().first) {
    if (c.kind == CategoryKind.expense) {
      categories[c.name.toLowerCase()] ??= c.id;
    }
  }

  for (final line in lines) {
    final last = Period.containing(PeriodKind.month, line.month).last;
    // More came back than was spent that month: Calpay has no negative expense.
    final refund = line.amount < 0;
    await entries.save(
      EntryDraft(
        kind: refund ? EntryKind.income : EntryKind.expense,
        accountId: account,
        amount: line.amount.abs(),
        occurredOn: last.isAfter(today) ? today : last,
        merchant: line.item,
        note: line.detail,
        splits: [
          (
            categoryId: refund
                ? BuiltInCategory.refunds
                : categories[nameOf(line).toLowerCase()],
            amount: line.amount.abs(),
          ),
        ],
      ),
    );
  }
  await accounts.setArchived(account, true);
  await db.customStatement("DELETE FROM settings WHERE key = 'last_account'");
  if (lastAccount != null) {
    await db.customInsert(
      "INSERT INTO settings (key, value) VALUES ('last_account', ?)",
      variables: [Variable(lastAccount.read<String>('value'))],
    );
  }
}

Future<void> main(List<String> args) async {
  if (args.length != 2 && args.length != 3) {
    stderr.writeln(
      'Usage: import_history.dart '
      '<backup.calpay> <history.json> [accounts.json]',
    );
    exit(64);
  }
  if (!stdin.hasTerminal) {
    stderr.writeln('Run this in a terminal: it asks for a password.');
    exit(64);
  }
  final lines = readHistory(File(args[1]).readAsStringSync());
  final accounts = args.length == 3
      ? readAccounts(File(args[2]).readAsStringSync())
      : null;
  stdout.write('Password of the backup (not shown): ');
  final String password;
  stdin.echoMode = false;
  try {
    password = stdin.readLineSync() ?? '';
  } finally {
    stdin.echoMode = true;
    stdout.writeln();
  }
  try {
    final file = await importHistory(
      File(args[0]),
      lines,
      password: password,
      accounts: accounts,
    );
    stdout.writeln('${lines.length} lines added. New file: ${file.path}');
  } on ImportProblem catch (e) {
    stderr.writeln('Nothing was created. ${e.message}');
    exit(1);
  }
}
