import 'dart:math';

import 'package:drift/drift.dart';

import '../money/period.dart';

part 'database.g.dart';

enum AccountKind { cash, mobileMoney, bank, crypto }

enum EntryKind { expense, income, transfer, revaluation }

enum CategoryKind { expense, income }

enum OccurrenceStatus { pending, confirmed, skipped }

enum ReceiptStatus { queued, ready, applied, failed }

enum EntrySource { manual, receipt, quickList, chat, recurring }

/// Built-in categories, found by ID because the owner can rename them.
abstract final class BuiltInCategory {
  static const toSortExpense = 'builtin-to-sort-expense';
  static const toSortIncome = 'builtin-to-sort-income';
  static const fees = 'builtin-fees';
  static const refunds = 'builtin-refunds';
}

/// Random 128-bit ID, so records made on two devices never collide.
String newId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Columns every table has, to be ready for sync (ADR-09).
mixin Record on Table {
  late final id = text().clientDefault(newId)();
  late final createdAt = dateTime().clientDefault(
    () => DateTime.now().toUtc(),
  )();
  late final updatedAt = dateTime().clientDefault(
    () => DateTime.now().toUtc(),
  )();
  late final deletedAt = dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Accounts extends Table with Record {
  late final name = text().withLength(min: 1, max: 60)();
  late final kind = textEnum<AccountKind>()();
  late final openingBalance = integer()();
  late final openedOn = text().map(const DayConverter())();
  late final archived = boolean().withDefault(const Constant(false))();
}

class Categories extends Table with Record {
  late final name = text().withLength(min: 1, max: 60)();
  late final kind = textEnum<CategoryKind>()();
  late final archived = boolean().withDefault(const Constant(false))();
}

@TableIndex(name: 'entries_by_date', columns: {#occurredOn})
@TableIndex(name: 'entries_by_account', columns: {#accountId})
@TableIndex(name: 'entries_by_target', columns: {#toAccountId})
class Entries extends Table with Record {
  late final kind = textEnum<EntryKind>()();
  @ReferenceName('spentFrom')
  late final accountId = text().references(Accounts, #id)();
  @ReferenceName('movedTo')
  late final toAccountId = text().nullable().references(Accounts, #id)();
  late final feeOfId = text().nullable().references(Entries, #id)();
  late final amount = integer()();
  late final originalAmount = integer().nullable()();
  late final originalCurrency = text().nullable()();
  late final rateMicros = integer().nullable()();
  late final occurredOn = text().map(const DayConverter())();
  late final merchant = text().nullable()();
  late final note = text().nullable()();
  late final source = textEnum<EntrySource>()();

  @override
  List<String> get customConstraints => [
    // Only a revaluation may be negative, and nothing is worth zero.
    "CHECK (amount > 0 OR (kind = 'revaluation' AND amount <> 0))",
    // Only a transfer has a second account, and it is a different one.
    "CHECK ((kind = 'transfer') = (to_account_id IS NOT NULL))",
    'CHECK (to_account_id IS NULL OR to_account_id <> account_id)',
  ];
}

@TableIndex(name: 'splits_by_entry', columns: {#entryId})
class EntrySplits extends Table with Record {
  late final entryId = text().references(Entries, #id)();
  late final categoryId = text().references(Categories, #id)();
  late final amount = integer()();

  @override
  List<String> get customConstraints => ['CHECK (amount > 0)'];
}

/// Applies from its day until the next one of the same category, and comes back
/// every [period]. Zero: no budget from that day on. Two columns keep the name
/// they had when every budget was monthly.
class Budgets extends Table with Record {
  late final categoryId = text().references(Categories, #id)();
  late final startsOn = text().named('from_month').map(const DayConverter())();
  late final amount = integer().named('monthly_limit')();
  late final period = textEnum<PeriodKind>().withDefault(
    const Constant('month'),
  )();

  /// Spent before the period that holds [startsOn], and counted in it alone.
  late final spentBefore = integer().withDefault(const Constant(0))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {categoryId, startsOn},
  ];

  @override
  List<String> get customConstraints => ['CHECK (monthly_limit >= 0)'];
}

/// An expense or income that comes back. The first due date also says on which
/// day the next ones fall.
@DataClassName('RecurringRuleRow')
class RecurringRules extends Table with Record {
  late final kind = textEnum<EntryKind>()();
  late final label = text().withLength(min: 1, max: 60)();
  late final accountId = text().references(Accounts, #id)();
  late final categoryId = text().references(Categories, #id)();
  late final amount = integer()();
  late final frequency = textEnum<Frequency>()();
  late final startsOn = text().map(const DayConverter())();

  @override
  List<String> get customConstraints => [
    'CHECK (amount > 0)',
    "CHECK (kind IN ('expense', 'income'))",
  ];
}

/// One due date of a rule. Only a confirmed one has an entry.
class Occurrences extends Table with Record {
  late final ruleId = text().references(RecurringRules, #id)();
  late final dueOn = text().map(const DayConverter())();
  late final status = textEnum<OccurrenceStatus>()();
  late final entryId = text().nullable().references(Entries, #id)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {ruleId, dueOn},
  ];

  @override
  List<String> get customConstraints => [
    "CHECK ((status = 'confirmed') = (entry_id IS NOT NULL))",
  ];
}

/// Money is set aside for it, and stays in its account.
class SavingsGoals extends Table with Record {
  late final name = text().withLength(min: 1, max: 60)();
  late final targetAmount = integer()();
  late final targetDate = text().map(const DayConverter())();

  @override
  List<String> get customConstraints => ['CHECK (target_amount > 0)'];
}

/// Money set aside for a goal or, below zero, taken back.
class GoalMovements extends Table with Record {
  late final goalId = text().references(SavingsGoals, #id)();
  late final amount = integer()();
  late final movedOn = text().map(const DayConverter())();

  @override
  List<String> get customConstraints => ['CHECK (amount <> 0)'];
}

/// The photo of a receipt. Erasing it leaves an empty record, marked as deleted.
/// See architecture 6.2 for the statuses.
class Receipts extends Table with Record {
  late final status = textEnum<ReceiptStatus>()();
  late final entryId = text().nullable().unique().references(Entries, #id)();
  late final attempts = integer().withDefault(const Constant(0))();
  late final draftJson = text().nullable()();
  late final image = blob().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK ((image IS NULL) = (deleted_at IS NOT NULL))',
    'CHECK (deleted_at IS NULL OR (draft_json IS NULL AND entry_id IS NULL))',
  ];
}

/// Small values such as the last used account.
class Settings extends Table {
  late final key = text()();
  late final value = text()();

  @override
  Set<Column> get primaryKey => {key};
}

class DayConverter extends TypeConverter<Day, String> {
  const DayConverter();
  @override
  Day fromSql(String fromDb) => Day.parse(fromDb);
  @override
  String toSql(Day value) => value.iso;
}

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Entries,
    EntrySplits,
    Budgets,
    RecurringRules,
    Occurrences,
    SavingsGoals,
    GoalMovements,
    Receipts,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [onFirstOpen] fills a new database, in the same transaction that creates it.
  AppDatabase(super.executor, {this.onFirstOpen});

  final Future<void> Function(AppDatabase db)? onFirstOpen;

  static const currentVersion = 6;

  @override
  int get schemaVersion => currentVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => transaction(() async {
      await m.createAll();
      await onFirstOpen?.call(this);
    }),
    // Each step can run again: the version is only written after the last one.
    onUpgrade: (m, from, _) async {
      if (from < 2) await m.createTable(budgets);
      if (from < 3) {
        await m.createTable(recurringRules);
        await m.createTable(occurrences);
      }
      if (from < 4) {
        await m.createTable(savingsGoals);
        await m.createTable(goalMovements);
      }
      if (from < 5) await m.createTable(receipts);
      if (from < 6) {
        // Already there when the table has just been created, or when an
        // upgrade stopped before its end.
        final there = {
          for (final c in await customSelect(
            'PRAGMA table_info(budgets)',
          ).get())
            c.read<String>('name'),
        };
        for (final column in <GeneratedColumn>[
          budgets.period,
          budgets.spentBefore,
        ]) {
          if (!there.contains(column.name)) await m.addColumn(budgets, column);
        }
      }
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}

/// Balance of the account called `a` in the query: opening balance plus every
/// movement. Always calculated, never stored (architecture 8.1).
const balanceSql = '''
  (a.opening_balance
    + coalesce((SELECT sum(CASE WHEN kind IN ('income', 'revaluation')
                           THEN amount ELSE -amount END)
        FROM entries WHERE account_id = a.id AND deleted_at IS NULL), 0)
    + coalesce((SELECT sum(amount)
        FROM entries WHERE to_account_id = a.id AND deleted_at IS NULL), 0))''';

/// The owner's order of the categories: a JSON list of IDs in the settings, as
/// it is one choice and not a fact about each category.
const categoryOrderKey = 'category_order';

/// Place of the category [id] in that order. Null, so to be put last: added
/// since, or nothing was ever moved.
String categoryPlace(String id) => '''
  (SELECT o.key FROM json_each((SELECT s.value FROM settings s
     WHERE s.key = '$categoryOrderKey')) o WHERE o.value = $id)''';
