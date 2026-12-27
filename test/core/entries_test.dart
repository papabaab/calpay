import 'dart:math';

import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/category_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

final _december = Period.containing(PeriodKind.month, Day(2026, 12, 25));

void main() {
  late AppDatabase db;
  late EntryRepository entries;
  late AccountRepository accounts;
  late CategoryRepository categories;

  Future<void> account(
    String id,
    int opening, {
    String openedOn = '2026-12-01',
  }) => db
      .into(db.accounts)
      .insert(
        AccountsCompanion.insert(
          id: Value(id),
          name: id,
          kind: AccountKind.cash,
          openingBalance: opening,
          openedOn: Day.parse(openedOn),
        ),
      );

  setUp(() async {
    db = AppDatabase(
      NativeDatabase.memory(),
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: false,
      ),
    );
    DateTime clock() => DateTime(2026, 12, 25, 23, 59);
    entries = EntryRepository(db, clock: clock);
    accounts = AccountRepository(db, clock: clock);
    categories = CategoryRepository(db, clock: clock);
    await account('cash', 10000);
    await account('bank', 100000);
  });
  tearDown(() => db.close());

  Future<String> categoryId(String name) async => (await (db.select(
    db.categories,
  )..where((c) => c.name.equals(name))).getSingle()).id;

  Future<String> spend(
    int amount, {
    String account = 'cash',
    Day? on,
    List<Split> splits = const [],
    EntryKind kind = EntryKind.expense,
    String? id,
  }) => entries.save(
    EntryDraft(
      kind: kind,
      accountId: account,
      amount: amount,
      occurredOn: on ?? Day(2026, 12, 25),
      splits: splits,
    ),
    id: id,
  );

  Future<String> move(
    int amount, {
    String from = 'bank',
    String to = 'cash',
    int fee = 0,
    Day? on,
    String? id,
  }) => entries.save(
    EntryDraft(
      kind: EntryKind.transfer,
      accountId: from,
      toAccountId: to,
      amount: amount,
      fee: fee,
      occurredOn: on ?? Day(2026, 12, 25),
    ),
    id: id,
  );

  Future<int> balance(String id) async =>
      (await accounts.watchAll().first).singleWhere((a) => a.id == id).balance;

  Future<({int moneyIn, int moneyOut})> cashflow([Period? period]) async {
    final days = await entries.watchDays(period ?? _december).first;
    return (
      moneyIn: days.fold(0, (s, d) => s + d.moneyIn),
      moneyOut: days.fold(0, (s, d) => s + d.moneyOut),
    );
  }

  Future<Map<String, int>> totals() async => {
    for (final c in await entries.watchCategoryTotals(_december).first)
      c.name: c.amount,
  };

  Future<void> expectRejected(Future<String> f, Rejection reason) async {
    await expectLater(
      f,
      throwsA(isA<EntryRejected>().having((e) => e.reason, 'reason', reason)),
    );
    expect(await db.select(db.entries).get(), isEmpty);
    expect(await db.select(db.entrySplits).get(), isEmpty);
  }

  /// Movements that later tasks will create through the repository.
  Future<void> raw(EntryKind kind, int amount, {String? to}) => db
      .into(db.entries)
      .insert(
        EntriesCompanion.insert(
          kind: kind,
          accountId: 'bank',
          toAccountId: Value(to),
          amount: amount,
          occurredOn: Day(2026, 12, 10),
          source: EntrySource.manual,
        ),
      );

  test('balances and cashflow match a calculation by hand', () async {
    await spend(2500);
    await spend(620000, account: 'bank', kind: EntryKind.income);
    await raw(EntryKind.transfer, 30000, to: 'cash');
    await raw(EntryKind.revaluation, -700);
    final deleted = await spend(999);
    await (db.update(db.entries)..where((e) => e.id.equals(deleted))).write(
      EntriesCompanion(deletedAt: Value(DateTime.now())),
    );

    expect(await balance('cash'), 10000 - 2500 + 30000);
    expect(await balance('bank'), 100000 + 620000 - 30000 - 700);
    expect(await cashflow(), (moneyIn: 620000, moneyOut: 2500));
  });

  test('cashflow only counts its own month', () async {
    await account('old', 0, openedOn: '2026-01-01');
    await spend(1, account: 'old', on: Day(2026, 11, 30));
    await spend(2, account: 'old', on: Day(2026, 12, 1));
    expect((await cashflow()).moneyOut, 2);
    expect((await cashflow(_december.previous)).moneyOut, 1);
  });

  test('without a category, an expense is saved under "À classer"', () async {
    await spend(500);
    final split = await db.select(db.entrySplits).getSingle();
    expect(split.categoryId, BuiltInCategory.toSortExpense);
    expect(split.amount, 500);
  });

  test('splits that do not add up are refused and nothing is saved', () async {
    final food = await categoryId('Alimentation');
    final home = await categoryId('Maison');
    await expectRejected(
      spend(
        11400,
        splits: [
          (categoryId: food, amount: 8900),
          (categoryId: home, amount: 2499),
        ],
      ),
      Rejection.splits,
    );
    await spend(
      11400,
      splits: [
        (categoryId: food, amount: 8900),
        (categoryId: home, amount: 2500),
      ],
    );
    expect(await db.select(db.entrySplits).get(), hasLength(2));
  });

  test(
    'a failure after the entry is written leaves nothing behind',
    () => expectRejected(
      spend(100, splits: [(categoryId: 'unknown', amount: 100)]),
      Rejection.category,
    ),
  );

  test('wrong dates, accounts, amounts and categories are refused', () async {
    await expectRejected(
      spend(100, on: Day(2026, 12, 26)),
      Rejection.futureDate,
    );
    await expectRejected(
      spend(100, on: Day(2026, 11, 30)),
      Rejection.beforeOpening,
    );
    await expectRejected(spend(100, account: 'nope'), Rejection.account);
    await expectRejected(spend(0), Rejection.amount);
    final salary = await categoryId('Salaire');
    await expectRejected(
      spend(100, splits: [(categoryId: salary, amount: 100)]),
      Rejection.category,
    );
  });

  test('the database itself refuses impossible entries', () async {
    await expectLater(raw(EntryKind.expense, -5), throwsA(anything));
    await expectLater(raw(EntryKind.transfer, 5), throwsA(anything));
    await expectLater(
      raw(EntryKind.transfer, 5, to: 'bank'),
      throwsA(anything),
    );
    await expectLater(raw(EntryKind.expense, 5, to: 'cash'), throwsA(anything));
    await expectLater(raw(EntryKind.transfer, 5, to: 'x'), throwsA(anything));
  });

  test(
    'screens follow a new entry, and the last account comes first',
    () async {
      final flows = <int>[];
      final sub = entries
          .watchDays(_december)
          .listen((f) => flows.add(f.fold(0, (s, d) => s + d.moneyOut)));
      await pumpEventQueue();
      await spend(300, account: 'bank');
      await pumpEventQueue();
      await sub.cancel();
      expect(flows, [0, 300]);
      final names = await entries.watchAccountNames().first;
      expect(names.map((a) => a.id), ['bank', 'cash']);
    },
  );

  test('a renamed "À classer" still works', () async {
    await (db.update(db.categories)
          ..where((c) => c.id.equals(BuiltInCategory.toSortExpense)))
        .write(const CategoriesCompanion(name: Value('Divers')));
    await spend(500);
    expect(await db.select(db.entries).get(), hasLength(1));
  });

  group('changing and deleting', () {
    test(
      'create, edit, delete and undo each leave the right balance',
      () async {
        final id = await spend(2500);
        expect(await balance('cash'), 7500);
        await spend(4000, account: 'bank', id: id);
        expect(await balance('cash'), 10000);
        expect(await balance('bank'), 96000);
        expect(await totals(), {'À classer': 4000});
        await entries.delete(id);
        expect(await balance('bank'), 100000);
        expect(await totals(), isEmpty);
        await entries.restore(id);
        expect(await balance('bank'), 96000);
        expect(await totals(), {'À classer': 4000});
      },
    );

    test('an entry keeps its kind, and a deleted one cannot change', () async {
      final id = await spend(2500);
      await expectLater(
        spend(100, kind: EntryKind.income, id: id),
        throwsA(isA<EntryRejected>()),
      );
      await entries.delete(id);
      await expectLater(spend(100, id: id), throwsA(isA<EntryRejected>()));
      await entries.restore(id);
      expect(await balance('cash'), 7500);
    });

    test('a failed edit changes nothing', () async {
      final id = await spend(2500);
      await expectLater(
        spend(9000, id: id, splits: [(categoryId: 'unknown', amount: 9000)]),
        throwsA(isA<EntryRejected>()),
      );
      expect(await balance('cash'), 7500);
      expect(await totals(), {'À classer': 2500});
    });

    test('undo is refused when the account now starts later', () async {
      final id = await spend(2500, on: Day(2026, 12, 2));
      await entries.delete(id);
      await accounts.save(
        id: 'cash',
        name: 'cash',
        kind: AccountKind.cash,
        openingBalance: 10000,
        openedOn: Day(2026, 12, 20),
      );
      await expectLater(entries.restore(id), throwsA(isA<EntryRejected>()));
      expect(await balance('cash'), 10000);
    });

    test('a refund is income in its own category', () async {
      await spend(
        700,
        kind: EntryKind.income,
        splits: [(categoryId: BuiltInCategory.refunds, amount: 700)],
      );
      expect(await totals(), {'Remboursements': 700});
      expect(await cashflow(), (moneyIn: 700, moneyOut: 0));
    });
  });

  group('transfers', () {
    test('change both balances, and only the fee is spent', () async {
      await move(30000, fee: 500);
      expect(await balance('bank'), 69500);
      expect(await balance('cash'), 40000);
      expect(await cashflow(), (moneyIn: 0, moneyOut: 500));
      expect(await totals(), {'Frais': 500});
    });

    test('the fee follows its transfer', () async {
      final id = await move(30000, fee: 500);
      await entries.delete(id);
      expect(await balance('bank'), 100000);
      expect(await balance('cash'), 10000);
      expect((await cashflow()).moneyOut, 0);
      await entries.restore(id);
      expect(await balance('bank'), 69500);
      expect((await cashflow()).moneyOut, 500);

      // Other way round, other day, other fee.
      final day = Day(2026, 12, 3);
      await move(1000, from: 'cash', to: 'bank', fee: 70, on: day, id: id);
      expect(await balance('cash'), 8930);
      expect(await balance('bank'), 101000);
      final fee = (await entries.watchLines(_december, limit: 9).first)
          .singleWhere((l) => l.feeOfId == id);
      expect((fee.amount, fee.occurredOn, fee.account), (70, day, 'cash'));
    });

    test('a fee removed earlier does not come back with an undo', () async {
      final id = await move(30000, fee: 500);
      await move(30000, id: id);
      await entries.delete(id);
      await entries.restore(id);
      expect((await cashflow()).moneyOut, 0);
      expect(await balance('bank'), 70000);
    });

    test('a fee cannot be changed or deleted alone', () async {
      await move(30000, fee: 500);
      final lines = await entries.watchLines(_december, limit: 9).first;
      final fee = lines.singleWhere((l) => l.feeOfId != null).id;
      await entries.delete(fee);
      expect((await cashflow()).moneyOut, 500);
      await expectLater(
        spend(1, account: 'bank', id: fee),
        throwsA(isA<EntryRejected>()),
      );
    });

    test('impossible transfers are refused', () async {
      await expectRejected(move(5, to: 'bank'), Rejection.sameAccount);
      await expectRejected(move(5, fee: -1), Rejection.fee);
      await expectRejected(move(5, to: 'nope'), Rejection.account);
      await account('new', 0, openedOn: '2026-12-20');
      final before = Day(2026, 12, 19);
      await expectRejected(
        move(5, to: 'new', on: before),
        Rejection.beforeOpening,
      );
      await expectRejected(
        move(5, from: 'new', on: before),
        Rejection.beforeOpening,
      );
    });
  });

  group('foreign currency', () {
    Future<String> pay(int fcfa, int cents, int rateMicros) => entries.save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: 'bank',
        amount: fcfa,
        occurredOn: Day(2026, 12, 25),
        foreign: (
          currency: Currency.eur,
          amount: cents,
          rateMicros: rateMicros,
        ),
      ),
    );

    test('amount, rate and FCFA value are kept, whatever comes next', () async {
      // 8 300 is what the bank charged, not the 8 199 of the calculation.
      final id = await pay(8300, 1250, 655957000);
      await pay(700, 100, 700000000);
      final saved = await entries.load(id);
      expect(saved.amount, 8300);
      expect(saved.foreign, (
        currency: Currency.eur,
        amount: 1250,
        rateMicros: 655957000,
      ));
      expect(await balance('bank'), 100000 - 8300 - 700);
      expect(await entries.lastRate(Currency.eur), 700000000);
      expect(await entries.lastRate(Currency.usd), null);
    });

    test('a zero amount or rate is refused', () async {
      await expectRejected(pay(1, 0, 655957000), Rejection.foreign);
      await expectRejected(pay(1, 1250, 0), Rejection.foreign);
    });
  });

  test('each part of a split counts in its own category', () async {
    final food = await categoryId('Alimentation');
    final home = await categoryId('Maison');
    final id = await spend(
      11400,
      splits: [
        (categoryId: food, amount: 8900),
        (categoryId: home, amount: 2500),
      ],
    );
    expect(await totals(), {'Alimentation': 8900, 'Maison': 2500});
    expect(await entries.watchLines(_december, limit: 9).first, hasLength(1));
    final inHome = await entries
        .watchLines(_december, categoryId: home, limit: 9)
        .first;
    expect(inHome.single.amount, 2500);
    expect((await entries.load(id)).splits, [
      (categoryId: food, amount: 8900),
      (categoryId: home, amount: 2500),
    ]);
  });

  group('accounts', () {
    test('the opening balance moves the balance by the same amount', () async {
      await spend(2500);
      await accounts.save(
        id: 'cash',
        name: ' Poche ',
        kind: AccountKind.cash,
        openingBalance: 12000,
        openedOn: Day(2026, 12, 1),
      );
      final cash = (await accounts.watchAll().first).first;
      expect((cash.name, cash.balance), ('Poche', 9500));
    });

    test('cannot start after their first entry, in or out', () async {
      await move(5, on: Day(2026, 12, 10));
      Future<void> open(String id, int day) => accounts.save(
        id: id,
        name: id,
        kind: AccountKind.cash,
        openingBalance: 0,
        openedOn: Day(2026, 12, day),
      );
      for (final id in ['cash', 'bank']) {
        await expectLater(
          open(id, 11),
          throwsA(
            isA<AccountRejected>().having(
              (e) => e.firstEntry,
              'firstEntry',
              Day(2026, 12, 10),
            ),
          ),
        );
        await open(id, 10);
      }
      await expectLater(open('cash', 26), throwsA(isA<AccountRejected>()));
    });

    test('an archived one leaves the forms and keeps its past', () async {
      await spend(2500);
      await accounts.setArchived('cash', true);
      final names = await entries.watchAccountNames().first;
      expect(names.map((a) => a.id), ['bank']);
      expect(await balance('cash'), 7500);
      expect(await entries.watchLines(_december, limit: 9).first, hasLength(1));
    });
  });

  group('categories', () {
    test(
      'an archived one leaves the forms and stays in past figures',
      () async {
        final food = await categoryId('Alimentation');
        await spend(500, splits: [(categoryId: food, amount: 500)]);
        final all = await categories.watchAll().first;
        await categories.setArchived(all.firstWhere((c) => c.id == food), true);
        final names = await entries.watchExpenseCategoryNames().first;
        expect(names.map((c) => c.id), isNot(contains(food)));
        expect(await totals(), {'Alimentation': 500});
      },
    );

    test('the ones Calpay needs are renamed, never archived', () async {
      final needed = (await categories.watchAll().first).where(
        (c) => c.required,
      );
      expect(needed, hasLength(3));
      for (final c in needed) {
        await categories.rename(c.id, 'Autre nom');
        expect(() => categories.setArchived(c, true), throwsArgumentError);
      }
      await spend(500);
      expect(await totals(), {'Autre nom': 500});
    });

    test('the order chosen by hand is the same everywhere', () async {
      Future<List<String>> forms() async => [
        for (final c in await entries.watchExpenseCategoryNames().first) c.name,
      ];
      Future<List<String>> budgets() async => [
        for (final b in await BudgetRepository(
          db,
        ).watchMonth(Day(2026, 12, 25)).first)
          if (b.id != BuiltInCategory.fees) b.name,
      ];
      final before = await forms();
      expect(await budgets(), before);
      final income = [
        for (final c in await categories.watchAll().first)
          if (c.kind == CategoryKind.income) c.id,
      ];

      // The last one first. An ID that no longer exists is left out.
      final seen = <List<String>>[];
      final listening = entries.watchExpenseCategoryNames().listen(
        (all) => seen.add([for (final c in all) c.name]),
      );
      await pumpEventQueue();
      await categories.reorder([await categoryId(before.last), 'gone']);
      await pumpEventQueue();
      await listening.cancel();
      final wanted = [before.last, ...before.take(before.length - 1)];
      expect(seen, [before, wanted]); // the open screens follow
      expect(await forms(), wanted);
      expect(await budgets(), wanted);
      expect([
        for (final c in await categories.watchAll().first)
          if (c.kind == CategoryKind.income) c.id,
      ], income);

      // A new one goes last, a renamed one keeps its place.
      await categories.add('Sport', CategoryKind.expense);
      await categories.rename(await categoryId(before.last), 'Autre nom');
      expect(await forms(), ['Autre nom', ...wanted.skip(1), 'Sport']);
    });

    test('an empty name is refused', () {
      expect(
        () => categories.add('  ', CategoryKind.income),
        throwsArgumentError,
      );
    });
  });

  group('crypto', () {
    setUp(
      () => accounts.save(
        name: 'Crypto',
        kind: AccountKind.crypto,
        openingBalance: 100000,
        openedOn: Day(2026, 12, 1),
      ),
    );

    test('the balance becomes the typed value, cashflow stays', () async {
      final id = (await accounts.watchAll().first).last.id;
      for (final value in [116000, 90000, 90000, 0, 5]) {
        await entries.setValue(id, value);
        expect(await balance(id), value);
      }
      expect(await cashflow(), (moneyIn: 0, moneyOut: 0));
      expect(await totals(), isEmpty);
      // The unchanged value saved nothing.
      expect(await db.select(db.entries).get(), hasLength(4));
      await expectLater(
        entries.setValue('cash', 5),
        throwsA(isA<EntryRejected>()),
      );
    });
  });

  test('for every period, categories and bars add up to the total', () async {
    final random = Random(7);
    await account('old', 0, openedOn: '2025-01-01');
    final names = [null, await categoryId('Transport'), BuiltInCategory.fees];
    for (var i = 0; i < 150; i++) {
      final a = 1 + random.nextInt(900), b = 1 + random.nextInt(900);
      await spend(
        a + b,
        account: 'old',
        on: Day(2025, 11, 20).plusDays(random.nextInt(400)),
        splits: [
          (categoryId: names[random.nextInt(3)], amount: a),
          (categoryId: names[random.nextInt(3)], amount: b),
        ],
      );
    }
    for (final kind in PeriodKind.values) {
      for (final day in [
        Day(2025, 12, 31),
        Day(2026, 2, 28),
        Day(2026, 12, 25),
      ]) {
        final period = Period.containing(kind, day);
        final flow = await cashflow(period);
        final byCategory = await entries.watchCategoryTotals(period).first;
        expect(byCategory.fold(0, (s, c) => s + c.amount), flow.moneyOut);
        if (period.parts.isEmpty) continue;
        var bars = 0;
        for (final part in period.parts) {
          bars += (await cashflow(part)).moneyOut;
        }
        expect(bars, flow.moneyOut, reason: '$kind $day');
      }
    }
  });
}
