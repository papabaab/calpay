import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/category_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late BudgetRepository budgets;
  late EntryRepository entries;
  late Map<String, String> category; // by name
  late List<String> accounts;
  var now = DateTime(2026, 12, 20);

  setUp(() async {
    now = DateTime(2026, 12, 20);
    db = AppDatabase(
      NativeDatabase.memory(),
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: true,
        now: DateTime(2026, 1, 1),
      ),
    );
    budgets = BudgetRepository(db, clock: () => now);
    entries = EntryRepository(db, clock: () => now);
    category = {
      for (final c in await CategoryRepository(db).watchAll().first)
        if (c.kind == CategoryKind.expense) c.name: c.id,
    };
    accounts = [for (final a in await entries.watchAccountNames().first) a.id];
  });
  tearDown(() => db.close());

  Future<String> spend(int amount, {String on = 'Alimentation', Day? day}) =>
      entries.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: accounts.first,
          amount: amount,
          occurredOn: day ?? Day.of(now),
          splits: [(categoryId: category[on], amount: amount)],
        ),
      );
  Future<BudgetStatus> status(String name, [Day? day]) async =>
      (await budgets.watch(day ?? Day.of(now)).first).singleWhere(
        (b) => b.name == name,
      );
  Future<List<(String, int)>> reached() async => [
    for (final b in await budgets.newlyReached()) (b.name, b.level),
  ];

  test('changing or removing a budget leaves past months alone', () async {
    final food = category['Alimentation']!;
    now = DateTime(2026, 3, 31, 23, 59);
    await budgets.set(food, 100);
    now = DateTime(2026, 5, 1);
    await budgets.set(food, 200);
    await budgets.set(food, 300); // same month: the last one counts
    now = DateTime(2026, 8, 15);
    await budgets.set(food, 0);
    Future<int> limit(int month) async =>
        (await status('Alimentation', Day(2026, month + 1, 0))).limit;
    expect(
      [
        for (final m in [2, 3, 4, 5, 7, 8, 12]) await limit(m),
      ],
      [0, 100, 100, 300, 300, 0, 0],
    );
    expect(() => budgets.set(food, -1), throwsArgumentError);
  });

  test('told once at exactly 80 % and at exactly 100 %', () async {
    await budgets.set(category['Alimentation']!, 10000);
    await spend(7999);
    expect(await reached(), isEmpty);
    await spend(1);
    expect(await reached(), [('Alimentation', 80)]);
    expect(await reached(), isEmpty);
    await spend(1999);
    expect(await reached(), isEmpty);
    final last = await spend(1);
    expect(await reached(), [('Alimentation', 100)]);
    await spend(500);
    expect(await reached(), isEmpty);
    expect((await status('Alimentation')).left, -500);

    // Back below, then reached again: told again.
    await entries.delete(last);
    await spend(100, day: Day(2026, 11, 30)); // another month
    expect(await reached(), isEmpty);
    now = DateTime(2027, 1, 1);
    expect((await status('Alimentation')).spent, 0);
    await spend(8000);
    expect(await reached(), [('Alimentation', 80)]);
  });

  test('told again only after going back below', () async {
    await budgets.set(category['Transport']!, 100);
    final id = await spend(100, on: 'Transport');
    expect(await reached(), [('Transport', 100)]);
    await entries.delete(id);
    expect(await reached(), isEmpty);
    await entries.restore(id);
    expect(await reached(), [('Transport', 100)]);
  });

  test('a budget already passed when it is set is not told', () async {
    await budgets.set(category['Loisirs']!, 1000);
    await spend(900);
    await spend(900, on: 'Loisirs');
    await budgets.set(category['Alimentation']!, 1000);
    // The other one is still to be told.
    expect(await reached(), [('Loisirs', 80)]);
    await spend(100);
    expect(await reached(), [('Alimentation', 100)]);
  });

  test('turned off: silent, and no flood when turned on again', () async {
    await budgets.set(category['Alimentation']!, 100);
    await budgets.setAlerts(false);
    expect(await budgets.watchAlerts().first, isFalse);
    await spend(90);
    expect(await reached(), isEmpty);
    await budgets.setAlerts(true);
    expect(await budgets.watchAlerts().first, isTrue);
    expect(await reached(), isEmpty);
    await spend(10);
    expect(await reached(), [('Alimentation', 100)]);
  });

  test('a split counts in its own category, a transfer does not', () async {
    await entries.save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: accounts.first,
        amount: 1000,
        occurredOn: Day.of(now),
        splits: [
          (categoryId: category['Alimentation'], amount: 700),
          (categoryId: category['Transport'], amount: 300),
        ],
      ),
    );
    await entries.save(
      EntryDraft(
        kind: EntryKind.transfer,
        accountId: accounts[0],
        toAccountId: accounts[1],
        amount: 5000,
        fee: 50,
        occurredOn: Day.of(now),
      ),
    );
    final all = await budgets.watch(Day.of(now)).first;
    expect(
      {
        for (final b in all)
          if (b.spent > 0) b.name: b.spent,
      },
      {'Alimentation': 700, 'Transport': 300, 'Frais': 50},
    );
    expect(all.map((b) => b.name), isNot(contains('À classer')));
    await CategoryRepository(db).setArchived(
      (await CategoryRepository(
        db,
      ).watchAll().first).firstWhere((c) => c.name == 'Transport'),
      true,
    );
    expect(
      (await budgets.watch(Day.of(now)).first).map((b) => b.name),
      isNot(contains('Transport')),
    );
  });

  test('average of the last six full months, or fewer', () async {
    final food = category['Alimentation']!;
    await db.customStatement("UPDATE accounts SET opened_on = '2025-01-01'");
    await spend(999); // this month is not over: not counted
    expect(await budgets.average(food), isNull);
    await spend(100, day: Day(2026, 11, 30));
    expect(await budgets.average(food), (amount: 100, count: 1));
    await spend(101, day: Day(2026, 9, 1));
    expect(await budgets.average(food), (amount: 67, count: 3)); // 201 / 3
    await spend(5000, day: Day(2026, 5, 31)); // too old, but gives six months
    expect(await budgets.average(food), (amount: 34, count: 6)); // 33.5
    expect(await budgets.average(category['Loisirs']!), isNull);
  });

  test('what was spent before counts once, in the period under way', () async {
    final food = category['Alimentation']!;
    now = DateTime(2027, 1, 2);
    await spend(40, day: Day(2026, 12, 28));
    await spend(500, day: Day(2026, 12, 29));
    await spend(70, day: Day(2026, 12, 31));
    await spend(9, on: 'Transport', day: Day(2026, 12, 31));
    final since = await budgets.spentBefore(
      food,
      PeriodKind.month,
      Day(2026, 12, 29),
    );
    expect(since, 570);
    await spend(1000); // in January: counted by itself
    expect(
      await budgets.spentBefore(food, PeriodKind.month, Day(2026, 12, 29)),
      570,
    );
    await budgets.set(food, 2000, before: since);
    final january = await status('Alimentation');
    expect((january.spent, january.before, january.left), (1570, 570, 430));
    // A new amount in the same month, a few days later.
    now = DateTime(2027, 1, 20);
    await budgets.set(food, 3000, before: january.before);
    expect((await status('Alimentation')).spent, 1570);
    // December, seen from January, and February: untouched.
    final december = await budgets
        .watchIn(Period.containing(PeriodKind.month, Day(2026, 12, 5)))
        .first;
    expect(december.firstWhere((b) => b.id == food).spent, 610);
    now = DateTime(2027, 2, 1);
    final february = await status('Alimentation');
    expect((february.limit, february.spent, february.before), (3000, 0, 0));
    expect(() => budgets.set(food, 1, before: -1), throwsArgumentError);
    expect(
      () => budgets.set(food, 1, period: PeriodKind.day),
      throwsArgumentError,
    );
  });

  test('a budget lasts from a week to a year', () async {
    final food = category['Alimentation']!;
    now = DateTime(2026, 11, 1);
    await budgets.set(food, 900); // by month
    now = DateTime(2027, 1, 2); // a Saturday
    for (final (i, day) in [
      Day(2026, 12, 27), // the Sunday before
      Day(2026, 12, 28),
      Day(2027, 1, 1),
    ].indexed) {
      await spend([1, 10, 100][i], day: day);
    }
    Future<(String, String, int)> now_() async {
      final b = await status('Alimentation');
      return (b.period.first.iso, b.period.last.iso, b.spent);
    }

    // The week started before the month of the budget it replaces.
    await budgets.set(food, 50, period: PeriodKind.week);
    expect(await now_(), ('2026-12-28', '2027-01-03', 110));
    await budgets.set(food, 50, period: PeriodKind.month);
    expect(await now_(), ('2027-01-01', '2027-01-31', 100));
    now = DateTime(2027, 8, 31);
    await spend(1000);
    for (final (kind, first, last, spent) in [
      (PeriodKind.quarter, '2027-07-01', '2027-09-30', 1000),
      (PeriodKind.halfYear, '2027-07-01', '2027-12-31', 1000),
      (PeriodKind.year, '2027-01-01', '2027-12-31', 1100),
    ]) {
      await budgets.set(food, 50, period: kind);
      expect(await now_(), (first, last, spent));
    }
    // November still has its budget by month.
    final november = await budgets
        .watchIn(Period.containing(PeriodKind.month, Day(2026, 11, 2)))
        .first;
    final old = november.firstWhere((b) => b.id == food);
    expect((old.limit, old.period.kind), (900, PeriodKind.month));
  });

  test('each budget is told once per period of its own', () async {
    now = DateTime(2027, 1, 6);
    await budgets.set(category['Alimentation']!, 1000, period: PeriodKind.week);
    await budgets.set(category['Loisirs']!, 1000, period: PeriodKind.year);
    await spend(800);
    await spend(800, on: 'Loisirs');
    expect(await reached(), [('Alimentation', 80), ('Loisirs', 80)]);
    now = DateTime(2027, 1, 12); // another week
    await spend(800);
    expect(await reached(), [('Alimentation', 80)]);
    now = DateTime(2027, 2, 9); // another month, the same year
    expect(await reached(), isEmpty);
    await spend(200, on: 'Loisirs');
    expect(await reached(), [('Loisirs', 100)]);
  });

  test('what version 19 had told is not told again', () async {
    final food = category['Alimentation']!;
    await budgets.set(food, 1000);
    await spend(800);
    await db.customStatement(
      "INSERT OR REPLACE INTO settings (key, value) VALUES ('budget_levels', ?)",
      ['{"month":"2026-12-01","levels":{"$food":80}}'],
    );
    expect(await reached(), isEmpty);
    await spend(200);
    expect(await reached(), [('Alimentation', 100)]);
  });

  test('average by week and by year', () async {
    final food = category['Alimentation']!;
    await db.customStatement("UPDATE accounts SET opened_on = '2024-01-01'");
    now = DateTime(2027, 1, 2);
    await spend(70, day: Day(2026, 12, 27));
    await spend(30, day: Day(2026, 12, 14));
    expect(await budgets.average(food, PeriodKind.week), (
      amount: 50,
      count: 2,
    ));
    expect(await budgets.average(food, PeriodKind.year), (
      amount: 100,
      count: 1,
    ));
  });
}
