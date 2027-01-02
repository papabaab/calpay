import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/receipt_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/backup/backup.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import '../../tool/import_history.dart';

const password = "l'été à Dakar 2026 ";
// The repositories run at the real time here.
final today = Day.of(DateTime.now());

/// As large as the photo of a receipt.
final photo = () {
  final random = Random(1);
  return Uint8List.fromList(List.generate(200000, (_) => random.nextInt(256)));
}();
const GoogleAccount ownerA = (id: 'owner-a', email: 'a@example.com');
const GoogleAccount ownerB = (id: 'owner-b', email: 'b@example.com');

/// A folder and a key: what makes a phone, here.
class Phone {
  Phone(this.dir);
  final Directory dir;
  String? key;
  File get data => File('${dir.path}/calpay.db');
  List<String> get files =>
      [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();

  /// Makes this phone's key storage the current one.
  Future<T> use<T>(Future<T> Function() action) async {
    FlutterSecureStorage.setMockInitialValues({databaseKeyName: ?key});
    final result = await action();
    key = await keyStorage.read(key: databaseKeyName);
    return result;
  }

  Future<AppDatabase> open() => openAppDatabase(
    data,
    onFirstOpen: (db) => addStarterData(
      db,
      lookupAppLocalizations(const Locale('fr')),
      sampleAccounts: true,
    ),
  );
}

/// Everything in the database, except what is meant to differ.
Future<Map<String, String>> content(AppDatabase db) async => {
  for (final table
      in await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
          )
          .get())
    table.read<String>(
      'name',
    ): (await db
            .customSelect(
              'SELECT * FROM ${table.read<String>('name')}'
              '${table.read<String>('name') == 'settings' ? " WHERE key NOT IN ('google_id', 'google_email', 'last_backup', 'ai_agreed')" : ''}'
              ' ORDER BY 1',
            )
            .get())
        .map((r) => r.data)
        .toString(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true; // other files
  late Directory root;
  late Phone a;
  late Phone b;
  late File saved; // the file the owner keeps, outside both phones

  Phone phone(String name) =>
      Phone(Directory('${root.path}/$name')..createSync());

  setUp(() async {
    root = Directory.systemTemp.createTempSync('calpay_backup');
    a = phone('a');
    b = phone('b');
    saved = File('${root.path}/saved.calpay');
    await a.use(() async {
      final db = await a.open();
      await OwnerRepository(db).link(ownerA);
      await OwnerRepository(db).setAi(true);
      final entries = EntryRepository(db);
      final account = (await entries.watchAccountNames().first).first.id;
      for (var i = 1; i <= 30; i++) {
        await entries.save(
          EntryDraft(
            kind: EntryKind.expense,
            accountId: account,
            amount: i * 100,
            occurredOn: today,
            note: 'Reçu n° $i',
          ),
        );
      }
      final goals = GoalRepository(db);
      await goals.save(name: 'Vélo', target: 9000, date: today);
      await goals.move((await goals.watchAll().first).single.id, 400);
      await entries.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: account,
          amount: 100,
          occurredOn: today,
          source: EntrySource.receipt,
        ),
        // Typed while offline: still to be read.
        receiptId: await ReceiptRepository(db).add(photo),
        receiptDone: false,
      );
      final file = await createBackup(
        db,
        a.dir,
        password: password,
        today: today,
      );
      await file.copy(saved.path);
      await cleanBackupFiles(a.dir);
      await db.close();
    });
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<void> restore(Phone phone, {GoogleAccount? google = ownerB}) async {
    final file = await prepareRestore(
      saved,
      phone.dir,
      password: password,
      google: google,
    );
    await replaceData(file, phone.data);
  }

  test('a backup restores on another phone, nothing missing', () async {
    late Map<String, String> before;
    late List<int> balances;
    await a.use(() async {
      final db = await a.open();
      before = await content(db);
      final all = await AccountRepository(db).watchAll().first;
      balances = [for (final x in all) x.balance];
      expect(await OwnerRepository(db).google(), ownerA);
      await db.close();
    });
    expect(balances.first, 25000 - 46600);

    await b.use(() async => (await b.open()).close());
    final keyB = b.key;
    expect(keyB, isNot(a.key));
    await b.use(() async {
      await restore(b);
      final db = await b.open();
      expect(await content(db), before);
      expect((await GoalRepository(db).watchAll().first).single.saved, 400);
      expect([
        for (final x in await AccountRepository(db).watchAll().first) x.balance,
      ], balances);
      final owner = OwnerRepository(db);
      expect(await owner.google(), ownerB);
      final receipt = (await db.select(db.receipts).get()).single;
      expect(receipt.image, photo);
      expect(receipt.status, ReceiptStatus.queued);
      expect(receipt.entryId, isNotNull);
      expect(await ReceiptRepository(db).nextQueued({}), receipt.id);
      expect(await owner.aiAgreed(), isFalse); // asked again there
      expect((await owner.watchBackup().first).last, today);
      await db.close();
    });
    expect(b.key, keyB);
    expect(a.files, ['calpay.db']);
    expect(b.files, ['calpay.db']);
  });

  test('the file is unreadable without its password', () async {
    expect(isEncrypted(saved), isTrue);
    final text = String.fromCharCodes(saved.readAsBytesSync());
    expect(text.contains('Reçu'), isFalse);
    expect(text.contains('CREATE TABLE'), isFalse);
    final raw = sql.sqlite3.open(saved.path);
    applyKey(raw, a.key!);
    expect(() => raw.select('SELECT * FROM settings'), throwsA(anything));
    raw.close();
  });

  test('a phone that lost its key gets its data back', () async {
    a.key = null;
    await a.use(() async {
      await expectLater(a.open(), throwsA(isA<DatabaseKeyLost>()));
      // Left by a crash: applied to the restored file, it would ruin it.
      File('${a.data.path}-journal').writeAsBytesSync(List.filled(5000, 7));
      await restore(a, google: null);
      final db = await a.open();
      expect(await db.select(db.entries).get(), hasLength(31));
      expect(await OwnerRepository(db).nextStep(), SetupStep.done);
      await db.close();
    });
    expect(a.files, ['calpay.db']);
  });

  // Its tables are those of the current version without the later ones:
  // migration_test.dart checks it against the saved description.
  for (final (version, later) in [
    (
      1,
      [
        'receipts',
        'goal_movements',
        'savings_goals',
        'occurrences',
        'recurring_rules',
        'budgets',
      ],
    ),
    (
      2,
      [
        'receipts',
        'goal_movements',
        'savings_goals',
        'occurrences',
        'recurring_rules',
      ],
    ),
    (3, ['receipts', 'goal_movements', 'savings_goals']),
    (4, ['receipts']),
    (5, <String>[]),
  ]) {
    test('a backup of version $version is restored', () async {
      final old = sql.sqlite3.open(saved.path);
      old.execute('PRAGMA kdf_iter = 600000');
      old.execute("PRAGMA key = 'l''été à Dakar 2026 '");
      for (final table in later) {
        old.execute('DROP TABLE $table');
      }
      if (version > 1) {
        for (final column in ['period', 'spent_before']) {
          old.execute('ALTER TABLE budgets DROP COLUMN $column');
        }
      }
      old.userVersion = version;
      old.close();
      await b.use(() async {
        await restore(b);
        final db = await b.open();
        expect(await db.select(db.entries).get(), hasLength(31));
        final food = (await db.select(db.categories).get()).first.id;
        await BudgetRepository(db).set(food, 5000);
        expect(await db.select(db.budgets).get(), hasLength(1));
        if (version < 3) {
          expect(await db.select(db.occurrences).get(), isEmpty);
        }
        expect(
          await db.select(db.savingsGoals).get(),
          hasLength(version < 4 ? 0 : 1),
        );
        expect(
          await db.select(db.receipts).get(),
          hasLength(version < 5 ? 0 : 1),
        );
        await db.close();
      });
    });
  }

  group('the Excel history:', () {
    // Invented. This month is not over, and one amount is negative. Far away,
    // so that it always comes after the data of the phone, made at the real time.
    final now = DateTime(2099, 12, 26, 10);
    final lines = readHistory("""[
      {"month": "2022-03", "item": "Cell phone", "amount": 700, "detail": "300+400"},
      {"month": "2022-03", "item": "Water += Bill ", "amount": -50, "detail": "10-60"},
      {"month": "2024-02", "item": "Phone & Electronics", "amount": 900, "detail": "900"},
      {"month": "2024-02", "item": "transport", "amount": 40, "detail": "20*2"},
      {"month": "2099-12", "item": "Giveaway", "amount": 5, "detail": "5"}
    ]""");
    Future<File> import({String typed = password}) =>
        importHistory(saved, lines, password: typed, clock: () => now);
    List<String> outside() => [
      for (final f in root.listSync().whereType<File>())
        f.uri.pathSegments.last,
    ]..sort();

    test('is added, and no real balance moves', () async {
      final original = saved.readAsBytesSync();
      late List<AccountInfo> before;
      late List<NamedItem> quickAdd;
      late List<String> names;
      await a.use(() async {
        final db = await a.open();
        before = await AccountRepository(db).watchAll().first;
        quickAdd = await EntryRepository(db).watchAccountNames().first;
        names = [
          for (final c in await EntryRepository(
            db,
          ).watchExpenseCategoryNames().first)
            c.name,
        ];
        await db.close();
      });

      final result = await import();
      expect(saved.readAsBytesSync(), original);
      expect(outside(), ['saved + Excel.calpay', 'saved.calpay']);
      expect(isEncrypted(result), isTrue);
      saved = result;
      await expectLater(import(), throwsA(isA<ImportProblem>())); // twice
      expect(outside(), ['saved + Excel.calpay', 'saved.calpay']);

      await b.use(() async {
        await restore(b);
        final db = await b.open();
        final after = await AccountRepository(db).watchAll().first;
        expect(
          [for (final x in after) (x.name, x.balance, x.archived)],
          [
            for (final x in before) (x.name, x.balance, x.archived),
            (historyAccount, 0, true),
          ],
        );
        final entries = EntryRepository(db);
        expect(await entries.watchAccountNames().first, quickAdd);
        expect(
          [
            for (final c in await entries.watchExpenseCategoryNames().first)
              c.name,
          ],
          // "transport" is the one Calpay already has.
          [...names, 'Phone & Electronics', 'Giveaway'],
        );

        Future<List<Object>> month(int year, int month) async {
          final period = Period.containing(
            PeriodKind.month,
            Day(year, month, 1),
          );
          return [
            for (final l in await entries.watchLines(period, limit: 9).first)
              if (l.account == historyAccount)
                (l.occurredOn.iso, l.kind.name, l.merchant, l.note, l.amount),
          ];
        }

        expect(
          await month(2022, 3),
          unorderedEquals([
            ('2022-03-31', 'expense', 'Cell phone', '300+400', 700),
            ('2022-03-31', 'income', 'Water Bill', '10-60', 50),
          ]),
        );
        expect(await month(2024, 2), hasLength(2));
        expect(await month(2099, 12), [
          ('2099-12-26', 'expense', 'Giveaway', '5', 5),
        ]);
        final totals = await entries
            .watchCategoryTotals(
              Period.containing(PeriodKind.year, Day(2024, 1, 1)),
            )
            .first;
        expect(
          [for (final c in totals) (c.name, c.amount)],
          [('Phone & Electronics', 900), ('Transport', 40)],
        );
        await db.close();
      });
    });

    test('can start again with other accounts', () async {
      saved = await importHistory(
        saved,
        lines,
        password: password,
        clock: () => now,
        accounts: readAccounts("""[
          {"name": "Pocket", "kind": "cash", "balance": 300},
          {"name": "Coins", "kind": "crypto", "balance": 20}
        ]"""),
      );
      expect(outside(), ['saved + Excel + accounts.calpay', 'saved.calpay']);
      await b.use(() async {
        await restore(b);
        final db = await b.open();
        final after = await AccountRepository(db).watchAll().first;
        expect(
          [for (final x in after) (x.name, x.kind, x.balance, x.archived)],
          [
            ('Pocket', AccountKind.cash, 300, false),
            ('Coins', AccountKind.crypto, 20, false),
            (historyAccount, AccountKind.cash, 0, true),
          ],
        );
        final count = await db
            .customSelect('SELECT count(*) AS n FROM entries')
            .getSingle();
        expect(count.read<int>('n'), lines.length);
        await db.close();
      });
    });

    test('a wrong password leaves nothing behind', () async {
      await expectLater(
        import(typed: 'motdepasse faux'),
        throwsA(isA<ImportProblem>()),
      );
      expect(outside(), ['saved.calpay']);
    });
  });

  group('current data stays untouched:', () {
    Future<void> refused(
      RestoreProblem problem, {
      String typed = password,
    }) async {
      await b.use(() async => (await b.open()).close());
      final key = b.key;
      final before = b.data.readAsBytesSync();
      await b.use(
        () => expectLater(
          prepareRestore(
            saved,
            b.dir,
            password: typed,
            google: (id: 'x', email: null),
          ),
          throwsA(problem),
        ),
      );
      expect(b.data.readAsBytesSync(), before);
      expect(b.key, key);
      await cleanBackupFiles(b.dir);
      expect(b.files, ['calpay.db']);
    }

    test('wrong password', () async {
      await refused(RestoreProblem.wrongPassword, typed: password.trim());
    });

    test('not a backup', () async {
      for (final bytes in [
        <int>[],
        'Bonjour'.codeUnits,
        List.generate(9000, (i) => i * 7 % 256),
      ]) {
        saved.writeAsBytesSync(bytes);
        await refused(RestoreProblem.wrongPassword);
      }
    });

    test('damaged anywhere after the first page', () async {
      final good = saved.readAsBytesSync();
      for (final at in [5000, good.length ~/ 3, good.length - 100]) {
        saved.writeAsBytesSync([...good]..[at] ^= 0xff);
        await refused(RestoreProblem.damaged);
      }
    });

    test('cut short', () async {
      final good = saved.readAsBytesSync();
      saved.writeAsBytesSync(good.sublist(0, good.length ~/ 2));
      await refused(RestoreProblem.damaged);
    });

    test('made by a newer version', () async {
      final db = sql.sqlite3.open(saved.path);
      db.execute('PRAGMA kdf_iter = 600000');
      db.execute("PRAGMA key = 'l''été à Dakar 2026 '");
      db.userVersion = AppDatabase.currentVersion + 1;
      db.close();
      await refused(RestoreProblem.newerVersion);
    });

    test('stopped halfway, then started again', () async {
      await b.use(() async => (await b.open()).close());
      final before = b.data.readAsBytesSync();
      await b.use(() async {
        // Ready but never put in place: the last moment before the rename.
        await prepareRestore(saved, b.dir, password: password, google: ownerB);
        expect(b.data.readAsBytesSync(), before);
        final half = File('${b.dir.path}/restore.tmp');
        half.writeAsBytesSync(half.readAsBytesSync().sublist(0, 10000));
        await (await b.open()).close();
        await restore(b);
        final db = await b.open();
        expect(await db.select(db.entries).get(), hasLength(31));
        await db.close();
      });
      expect(b.files, ['calpay.db']);
    });
  });

  test('two clean-ups at the same time do not disturb each other', () async {
    for (var i = 0; i < 20; i++) {
      for (final n in [
        'file_dialog-1/picked',
        'file_dialog-2/picked',
        // From the photo gallery, then from the camera.
        '0b9c1d2e-1111-4222-8333-444455556666/IMG_1.jpg',
        '0b9c1d2e-1111-4222-8333-4444555566661234567.jpg',
      ]) {
        File('${root.path}/$n').createSync(recursive: true);
      }
      Directory('${root.path}/kept').createSync();
      File('${root.path}/restore.tmp').createSync();
      await Future.wait([
        for (var n = 0; n < 3; n++) ...[
          cleanPickedFiles(root),
          cleanBackupFiles(root),
        ],
      ]);
      expect(
        [
          for (final f in root.listSync())
            f.uri.pathSegments.lastWhere((s) => s != ''),
        ]..remove('saved.calpay'),
        unorderedEquals(['a', 'b', 'kept']),
      );
      expect(File('${root.path}/restore.tmp').existsSync(), isFalse);
    }
    await cleanPickedFiles(Directory('${root.path}/missing'));
  });
}
