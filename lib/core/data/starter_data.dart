import 'package:drift/drift.dart';

import '../../l10n/app_localizations.dart';
import '../db/database.dart';
import '../money/period.dart';

/// Fills a new database with categories in the phone's language.
/// [sampleAccounts] is for the debug app only: real accounts are typed by the
/// owner at first launch (task018).
Future<void> addStarterData(
  AppDatabase db,
  AppLocalizations t, {
  required bool sampleAccounts,
  DateTime? now,
}) async {
  final start = (now ?? DateTime.now()).toUtc();
  var position = 0;
  // Categories are listed by creation date, so each gets its own.
  DateTime next() => start.add(Duration(milliseconds: position++));

  Future<void> category(String name, CategoryKind kind, [String? id]) => db
      .into(db.categories)
      .insert(
        CategoriesCompanion.insert(
          id: Value.absentIfNull(id),
          name: name,
          kind: kind,
          createdAt: Value(next()),
        ),
      );

  const expense = CategoryKind.expense;
  const income = CategoryKind.income;
  for (final name in [
    t.catFood,
    t.catTransport,
    t.catHousing,
    t.catFamily,
    t.catBills,
    t.catLeisure,
    t.catHealth,
    t.catHome,
  ]) {
    await category(name, expense);
  }
  await category(t.catFees, expense, BuiltInCategory.fees);
  await category(t.catToSort, expense, BuiltInCategory.toSortExpense);
  await category(t.catSalary, income);
  await category(t.catRefunds, income, BuiltInCategory.refunds);
  await category(t.catOtherIncome, income);
  await category(t.catToSort, income, BuiltInCategory.toSortIncome);

  if (!sampleAccounts) return;
  final today = Day.of(now ?? DateTime.now());
  for (final (name, kind, balance) in [
    ('Espèces', AccountKind.cash, 25000),
    ('Wave', AccountKind.mobileMoney, 60000),
    ('Banque', AccountKind.bank, 400000),
  ]) {
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            name: name,
            kind: kind,
            openingBalance: balance,
            openedOn: Day(today.year, today.month, 1),
            createdAt: Value(next()),
          ),
        );
  }
}
