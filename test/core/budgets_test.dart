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
      (await budgets.watchMonth(day ?? Day.of(now)).first).singleWhere(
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
        (await status('Alimentation', Day(2026, month, 28))).limit;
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
    final all = await budgets.watchMonth(Day.of(now)).first;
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
      (await budgets.watchMonth(Day.of(now)).first).map((b) => b.name),
      isNot(contains('Transport')),
    );
  });

  test('average of the last six full months, or fewer', () async {
    final food = category['Alimentation']!;
    await db.customStatement("UPDATE accounts SET opened_on = '2025-01-01'");
    await spend(999); // this month is not over: not counted
    expect(await budgets.average(food), isNull);
    await spend(100, day: Day(2026, 11, 30));
    expect(await budgets.average(food), (amount: 100, months: 1));
    await spend(101, day: Day(2026, 9, 1));
    expect(await budgets.average(food), (amount: 67, months: 3)); // 201 / 3
    await spend(5000, day: Day(2026, 5, 31)); // too old, but gives six months
    expect(await budgets.average(food), (amount: 34, months: 6)); // 33.5
    expect(await budgets.average(category['Loisirs']!), isNull);
  });
}
