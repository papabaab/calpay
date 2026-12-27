import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/recurring_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late RecurringRepository recurring;
  late EntryRepository entries;
  late List<String> accounts;
  late DateTime now;

  setUp(() async {
    now = DateTime(2027, 1, 15);
    db = AppDatabase(
      NativeDatabase.memory(),
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: true,
        now: DateTime(2026, 1, 1),
      ),
    );
    entries = EntryRepository(db, clock: () => now);
    recurring = RecurringRepository(db, entries, clock: () => now);
    accounts = [for (final a in await entries.watchAccountNames().first) a.id];
  });
  tearDown(() => db.close());

  RuleDraft draft({
    Day? next,
    int amount = 1000,
    Frequency frequency = Frequency.monthly,
    EntryKind kind = EntryKind.expense,
  }) => RuleDraft(
    kind: kind,
    label: 'Loyer',
    accountId: accounts.last,
    amount: amount,
    frequency: frequency,
    next: next ?? Day.of(now),
  );
  Future<List<PendingItem>> pending() =>
      recurring.watchPending(Day.of(now)).first;
  Future<List<String>> waiting() async => [
    for (final p in await pending()) p.dueOn.iso,
  ];
  Future<RecurringRule> rule() async =>
      (await recurring.watchRules(Day.of(now)).first).single;
  Future<Map<String, int>> balances() async => {
    for (final a in await AccountRepository(db).watchAll().first)
      a.id: a.balance,
  };

  test('due dates are counted from the first one', () {
    List<String> dates(Frequency f, Day first, int count) => [
      for (var n = 0; n < count; n++) f.due(first, n).iso,
    ];
    expect(dates(Frequency.monthly, Day(2026, 12, 31), 5), [
      '2026-12-31',
      '2027-01-31',
      '2027-02-28',
      '2027-03-31',
      '2027-04-30',
    ]);
    expect(dates(Frequency.yearly, Day(2028, 2, 29), 5), [
      '2028-02-29',
      '2029-02-28',
      '2030-02-28',
      '2031-02-28',
      '2032-02-29',
    ]);
    expect(dates(Frequency.weekly, Day(2026, 12, 25), 3), [
      '2026-12-25',
      '2027-01-01',
      '2027-01-08',
    ]);
  });

  test('after a long absence every missed date waits, only once', () async {
    await recurring.save(draft(next: Day(2027, 1, 31)));
    expect(await waiting(), isEmpty);
    now = DateTime(2027, 4, 2);
    await recurring.createDue();
    await recurring.createDue();
    expect(await waiting(), ['2027-01-31', '2027-02-28', '2027-03-31']);
    expect((await rule()).draft.next, Day(2027, 4, 30));
  });

  test('a pending item changes no balance, a confirmed one does', () async {
    final before = await balances();
    await recurring.save(draft());
    final item = (await pending()).single;
    expect(await balances(), before);

    await recurring.confirm(item.id);
    expect(await pending(), isEmpty);
    expect((await balances())[accounts.last], before[accounts.last]! - 1000);
    final entry = await db.select(db.entries).getSingle();
    expect(entry.source, EntrySource.recurring);
    expect(entry.note, 'Loyer');
    expect(entry.occurredOn, Day(2027, 1, 15));
    // Quick add still offers the same account first.
    expect((await entries.watchAccountNames().first).first.id, accounts.first);

    // A double tap records one entry.
    await expectLater(recurring.confirm(item.id), throwsStateError);
    expect(await db.select(db.entries).get(), hasLength(1));
    await recurring.createDue();
    expect(await pending(), isEmpty);

    await recurring.undo(item.id);
    expect(await balances(), before);
    expect(await waiting(), ['2027-01-15']);
  });

  test('another amount and date leave the rule alone', () async {
    await recurring.save(draft(kind: EntryKind.income));
    now = DateTime(2027, 1, 20);
    final item = (await pending()).single;
    // Not in the future: nothing is recorded and the item still waits.
    await expectLater(
      recurring.confirm(item.id, day: Day(2027, 1, 21)),
      throwsA(isA<EntryRejected>()),
    );
    expect(await waiting(), ['2027-01-15']);
    await recurring.confirm(item.id, amount: 1200, day: Day(2027, 1, 18));
    final entry = await db.select(db.entries).getSingle();
    expect((entry.amount, entry.occurredOn), (1200, Day(2027, 1, 18)));
    expect((await rule()).draft.amount, 1000);
  });

  test('a skipped date does not come back, unless undone', () async {
    await recurring.save(draft());
    final item = (await pending()).single;
    await recurring.skip(item.id);
    await recurring.createDue();
    expect(await pending(), isEmpty);
    expect(await db.select(db.entries).get(), isEmpty);
    await recurring.undo(item.id);
    expect(await waiting(), ['2027-01-15']);
  });

  test('changing the amount keeps the 31st', () async {
    await recurring.save(draft(next: Day(2027, 1, 31)));
    now = DateTime(2027, 2, 10);
    final r = await rule();
    expect(r.draft.next, Day(2027, 2, 28));
    await recurring.save(draft(next: r.draft.next, amount: 2000), id: r.id);
    now = DateTime(2027, 4, 1);
    await recurring.createDue();
    expect(await waiting(), ['2027-01-31', '2027-02-28', '2027-03-31']);
    expect((await pending()).map((p) => p.amount).toSet(), {2000});
  });

  test('a new rhythm creates nothing in the past', () async {
    await recurring.save(draft());
    now = DateTime(2027, 6, 1);
    final r = await rule();
    await recurring.save(
      draft(next: Day(2027, 6, 3), frequency: Frequency.weekly),
      id: r.id,
    );
    // What was due before the change still waits.
    expect(await waiting(), [
      for (var m = 1; m <= 5; m++) Day(2027, m, 15).iso,
    ]);
    now = DateTime(2027, 6, 10);
    await recurring.createDue();
    expect((await waiting()).skip(5), ['2027-06-03', '2027-06-10']);
    expect(
      () => recurring.save(draft(next: Day(2027, 6, 9))),
      throwsArgumentError,
    );
  });

  test('a deleted rule stops, and past entries stay', () async {
    await recurring.save(draft());
    await recurring.confirm((await pending()).single.id);
    now = DateTime(2027, 2, 20);
    await recurring.createDue();
    final id = (await rule()).id;
    await recurring.delete(id);
    now = DateTime(2027, 3, 20);
    await recurring.createDue();
    expect(await pending(), isEmpty);
    expect(await recurring.watchRules(Day.of(now)).first, isEmpty);
    expect(await db.select(db.entries).get(), hasLength(1));
    await recurring.restore(id);
    expect(await waiting(), ['2027-02-15', '2027-03-15']);
  });

  test('a clock set too far ahead leaves nothing on screen', () async {
    await recurring.save(draft(next: Day(2027, 2, 1)));
    now = DateTime(2030);
    await recurring.createDue();
    now = DateTime(2027, 2, 2);
    await recurring.createDue();
    expect(await waiting(), ['2027-02-01']);
    now = DateTime(2027, 3, 2);
    await recurring.createDue();
    expect(await waiting(), ['2027-02-01', '2027-03-01']);
  });
}
