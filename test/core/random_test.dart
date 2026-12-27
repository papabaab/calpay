import 'dart:io';
import 'dart:math';

import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// One movement in the separate calculation, kept in plain Dart lists.
class _Entry {
  _Entry(this.id, this.draft);
  final String id;
  EntryDraft draft;
  bool deleted = false;
}

/// QS-01. Replay a failure with: SEED=123 flutter test test/core/random_test.dart
void main() {
  test(
    '10 000 random operations match a separate calculation',
    () async {
      final seed = int.parse(
        Platform.environment['SEED'] ?? '${Random().nextInt(1 << 31)}',
      );
      // ignore: avoid_print
      print('SEED=$seed');
      final random = Random(seed);
      final now = DateTime(2026, 12, 25, 12);
      final db = AppDatabase(
        NativeDatabase.memory(),
        onFirstOpen: (db) => addStarterData(
          db,
          lookupAppLocalizations(const Locale('fr')),
          sampleAccounts: false,
        ),
      );
      addTearDown(db.close);
      final entries = EntryRepository(db, clock: () => now);
      final accounts = AccountRepository(db, clock: () => now);
      final start = Day(2025, 1, 1);

      for (final (name, kind) in [
        ('a', AccountKind.cash),
        ('b', AccountKind.bank),
        ('c', AccountKind.mobileMoney),
        ('x', AccountKind.crypto),
      ]) {
        await accounts.save(
          name: name,
          kind: kind,
          openingBalance: 1000,
          openedOn: start,
        );
      }
      final infos = await accounts.watchAll().first;
      final ids = [for (final a in infos) a.id];
      final crypto = ids.last;
      final opening = {for (final id in ids) id: 1000};
      final valued = <String, int>{crypto: 0}; // sum of value updates
      final model = <_Entry>[];
      final categories = {
        EntryKind.expense: <String?>[null],
        EntryKind.income: <String?>[null],
      };
      for (final c in await db.select(db.categories).get()) {
        categories[c.kind == CategoryKind.expense
                ? EntryKind.expense
                : EntryKind.income]!
            .add(c.id);
      }

      int amount() => 1 + random.nextInt(500000);
      EntryDraft draft(EntryKind kind) {
        final day = start.plusDays(random.nextInt(723));
        final from = random.nextInt(4);
        if (kind == EntryKind.transfer) {
          return EntryDraft(
            kind: kind,
            accountId: ids[from],
            toAccountId: ids[(from + 1 + random.nextInt(3)) % 4],
            amount: amount(),
            fee: random.nextBool() ? 0 : 1 + random.nextInt(900),
            occurredOn: day,
          );
        }
        final parts = <Split>[
          for (var i = 0; i <= random.nextInt(3); i++)
            (
              categoryId:
                  categories[kind]![random.nextInt(categories[kind]!.length)],
              amount: amount(),
            ),
        ];
        return EntryDraft(
          kind: kind,
          accountId: ids[from],
          amount: parts.fold(0, (s, p) => s + p.amount),
          splits: parts,
          occurredOn: day,
          foreign: random.nextInt(5) > 0
              ? null
              : (
                  currency: Currency.usd,
                  amount: amount(),
                  rateMicros: amount(),
                ),
        );
      }

      int balance(String id) {
        var sum = opening[id]! + (valued[id] ?? 0);
        for (final e in model) {
          if (e.deleted) continue;
          final d = e.draft;
          if (d.kind == EntryKind.income && d.accountId == id) sum += d.amount;
          if (d.kind == EntryKind.expense && d.accountId == id) sum -= d.amount;
          if (d.kind == EntryKind.transfer) {
            if (d.accountId == id) sum -= d.amount + d.fee;
            if (d.toAccountId == id) sum += d.amount;
          }
        }
        return sum;
      }

      Future<void> compare(int step) async {
        for (final a in await accounts.watchAll().first) {
          expect(a.balance, balance(a.id), reason: 'SEED=$seed step $step');
        }
        final year = Period.containing(PeriodKind.year, Day(2026, 1, 1));
        var moneyIn = 0, moneyOut = 0;
        final byCategory = <String, int>{};
        void count(String id, int amount) =>
            byCategory[id] = (byCategory[id] ?? 0) + amount;
        for (final e in model) {
          final d = e.draft;
          if (e.deleted || d.occurredOn.year != 2026) continue;
          if (d.kind == EntryKind.transfer) {
            moneyOut += d.fee;
            if (d.fee > 0) count(BuiltInCategory.fees, d.fee);
            continue;
          }
          final income = d.kind == EntryKind.income;
          income ? moneyIn += d.amount : moneyOut += d.amount;
          for (final p in d.splits) {
            count(
              p.categoryId ??
                  (income
                      ? BuiltInCategory.toSortIncome
                      : BuiltInCategory.toSortExpense),
              p.amount,
            );
          }
        }
        final days = await entries.watchDays(year).first;
        expect(days.fold(0, (s, d) => s + d.moneyIn), moneyIn);
        expect(days.fold(0, (s, d) => s + d.moneyOut), moneyOut);
        final totals = await entries.watchCategoryTotals(year).first;
        expect({for (final c in totals) c.id: c.amount}, byCategory);
      }

      const kinds = [EntryKind.expense, EntryKind.income, EntryKind.transfer];
      for (var step = 1; step <= 10000; step++) {
        final old = model.isEmpty ? null : model[random.nextInt(model.length)];
        switch (old == null ? 0 : random.nextInt(20)) {
          case < 10:
            final d = draft(kinds[random.nextInt(3)]);
            model.add(_Entry(await entries.save(d), d));
          case < 14:
            if (old!.deleted) break;
            final d = draft(old.draft.kind);
            await entries.save(d, id: old.id);
            old.draft = d;
          case < 17:
            await entries.delete(old!.id);
            old.deleted = true;
          case 17:
            if (!old!.deleted) break;
            await entries.restore(old.id);
            old.deleted = false;
          case 18:
            final value = random.nextInt(1000000);
            final before = balance(crypto);
            await entries.setValue(crypto, value);
            valued[crypto] = valued[crypto]! + value - before;
          default:
            final i = random.nextInt(4);
            final value = random.nextInt(2000000) - 1000000;
            await accounts.save(
              id: ids[i],
              name: infos[i].name,
              kind: infos[i].kind,
              openingBalance: value,
              openedOn: start,
            );
            opening[ids[i]] = value;
        }
        if (step % 500 == 0) await compare(step);
      }
      // The test itself must have done its work.
      expect(model.length, greaterThan(4000));
      expect(model.where((e) => e.deleted).length, greaterThan(200));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
