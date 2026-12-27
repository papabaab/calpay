import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late GoalRepository goals;

  setUp(() async {
    db = AppDatabase(
      NativeDatabase.memory(),
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: true,
        now: DateTime(2026, 1, 1),
      ),
    );
    goals = GoalRepository(db, clock: () => DateTime(2026, 12, 20));
  });
  tearDown(() => db.close());

  Future<Goal> only() async => (await goals.watchAll().first).single;
  Future<void> computer() =>
      goals.save(name: ' Ordinateur ', target: 600000, date: Day(2027, 11, 5));

  test('setting aside changes no balance and no cashflow', () async {
    final entries = EntryRepository(db, clock: () => DateTime(2026, 12, 20));
    final account = (await entries.watchAccountNames().first).first.id;
    await entries.save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: account,
        amount: 700,
        occurredOn: Day(2026, 12, 20),
      ),
    );
    final month = Period.containing(PeriodKind.month, Day(2026, 12, 20));
    Future<String> figures() async => [
      for (final a in await AccountRepository(db).watchAll().first) a.balance,
      for (final d in await entries.watchDays(month).first)
        (d.day.iso, d.moneyIn, d.moneyOut),
      for (final c in await entries.watchCategoryTotals(month).first)
        (c.name, c.amount),
      (await db.select(db.entries).get()).length,
    ].toString();
    final before = await figures();
    expect(before, contains('700'));

    await computer();
    final g = await only();
    expect((g.name, g.saved, g.left), ('Ordinateur', 0, 600000));
    await goals.move(g.id, 90000);
    await goals.move(g.id, -20000);
    expect((await only()).saved, 70000);
    expect(await figures(), before);
  });

  test('no more is taken back than was set aside', () async {
    await computer();
    final id = (await only()).id;
    final first = await goals.move(id, 500);
    await expectLater(goals.move(id, -501), throwsA(isA<NotEnoughSetAside>()));
    await expectLater(goals.move(id, 0), throwsArgumentError);
    expect((await only()).saved, 500);
    await goals.move(id, -200);
    // The 200 already came back: the 500 cannot be undone as a whole.
    await expectLater(goals.undoMove(first), throwsA(isA<NotEnoughSetAside>()));
    expect((await only()).saved, 300);
    final more = await goals.move(id, 50);
    await goals.undoMove(more);
    expect((await only()).saved, 300);
  });

  test('a deleted goal comes back with its money', () async {
    await computer();
    final id = (await only()).id;
    await goals.move(id, 500);
    await goals.delete(id);
    expect(await goals.watchAll().first, isEmpty);
    await goals.restore(id);
    expect((await only()).saved, 500);
  });

  test('the monthly amount follows what is left', () async {
    await computer();
    final id = (await only()).id;
    await goals.move(id, 90000);
    final g = await only();
    expect(g.monthly(Day(2026, 12, 20)), 42500); // 510 000 over 12 months
    expect(g.monthly(Day(2027, 10, 31)), 255000);
    expect(g.monthly(Day(2027, 11, 30)), 510000); // last month
    expect(g.monthly(Day(2028, 3, 1)), 510000); // too late
    await goals.move(id, 600000);
    final done = await only();
    expect((done.left, done.monthly(Day(2026, 12, 20))), (0, 0));
  });

  test('changing a goal keeps its money, and bad values are refused', () async {
    await computer();
    final id = (await only()).id;
    await goals.move(id, 500);
    await goals.save(id: id, name: 'PC', target: 400, date: Day(2027, 1, 1));
    final g = await only();
    expect((g.name, g.saved, g.left), ('PC', 500, 0));
    for (final (name, target) in [(' ', 5), ('x' * 61, 5), ('a', 0)]) {
      await expectLater(
        goals.save(name: name, target: target, date: Day(2027, 1, 1)),
        throwsArgumentError,
      );
    }
    expect(await goals.watchAll().first, hasLength(1));
  });
}
