import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';

/// A category and its budget during one month.
class BudgetStatus {
  const BudgetStatus({
    required this.id,
    required this.name,
    required this.limit,
    required this.spent,
  });
  final String id;
  final String name;

  /// Zero: no budget.
  final int limit;
  final int spent;

  /// Below zero once the budget is exceeded.
  int get left => limit - spent;
  int get percent => limit == 0 ? 0 : spent * 100 ~/ limit;

  /// What was reached: 0, 80 or 100.
  int get level => percent >= 100
      ? 100
      : percent >= 80
      ? 80
      : 0;
}

class BudgetRepository {
  BudgetRepository(this._db, {this._clock = DateTime.now});
  final AppDatabase _db;
  final DateTime Function() _clock;

  static const _alertsKey = 'budget_alerts';
  static const _levelsKey = 'budget_levels';

  /// Every category that can have a budget, for the month of [day].
  Stream<List<BudgetStatus>> watchMonth(Day day) => _month(day).watch();

  Selectable<BudgetStatus> _month(Day day) {
    final month = Period.containing(PeriodKind.month, day);
    return _db
        .customSelect(
          '''
          SELECT c.id, c.name, coalesce(b.monthly_limit, 0) AS budget,
                 coalesce(m.total, 0) AS spent
          FROM categories c
          LEFT JOIN (
            SELECT s.category_id, sum(s.amount) AS total FROM entries e
            JOIN entry_splits s ON s.entry_id = e.id AND s.deleted_at IS NULL
            WHERE e.deleted_at IS NULL AND e.occurred_on BETWEEN ?1 AND ?2
            GROUP BY s.category_id) m ON m.category_id = c.id
          LEFT JOIN budgets b ON b.category_id = c.id AND b.from_month = (
            SELECT max(from_month) FROM budgets
            WHERE category_id = c.id AND from_month <= ?1)
          WHERE c.deleted_at IS NULL AND NOT c.archived AND c.kind = 'expense'
            AND c.id <> '${BuiltInCategory.toSortExpense}'
          ORDER BY ${categoryPlace('c.id')} NULLS LAST, c.created_at, c.id''',
          variables: [
            Variable.withString(month.first.iso),
            Variable.withString(month.last.iso),
          ],
          readsFrom: {
            _db.categories,
            _db.budgets,
            _db.entries,
            _db.entrySplits,
            _db.settings,
          },
        )
        .map(
          (r) => BudgetStatus(
            id: r.read('id'),
            name: r.read('name'),
            limit: r.read('budget'),
            spent: r.read('spent'),
          ),
        );
  }

  /// Sets the budget from the current month on. Past months keep theirs.
  /// Zero removes it.
  Future<void> set(String categoryId, int limit) => _db.transaction(() async {
    if (limit < 0 || limit > maxAmount) throw ArgumentError('limit');
    final today = Day.of(_clock());
    final month = Period.containing(PeriodKind.month, today).first;
    final values = BudgetsCompanion(
      monthlyLimit: Value(limit),
      updatedAt: Value(_clock().toUtc()),
    );
    final changed =
        await (_db.update(_db.budgets)..where(
              (b) =>
                  b.categoryId.equals(categoryId) &
                  b.fromMonth.equalsValue(month),
            ))
            .write(values);
    if (changed == 0) {
      await _db
          .into(_db.budgets)
          .insert(
            values.copyWith(
              categoryId: Value(categoryId),
              fromMonth: Value(month),
            ),
          );
    }
    // The owner has just seen where this budget stands: no warning about it.
    final levels = await _levels(month);
    final status = (await _month(today).get()).where((b) => b.id == categoryId);
    levels[categoryId] = status.firstOrNull?.level ?? 0;
    await _saveLevels(month, levels);
  });

  /// Average spending of a month in this category, over the last six full
  /// months, or fewer when the data is more recent. Null: nothing to show.
  Future<({int amount, int months})?> average(String categoryId) async {
    final month = Period.containing(PeriodKind.month, Day.of(_clock())).first;
    final row = await _db
        .customSelect(
          '''
          SELECT (SELECT min(occurred_on) FROM entries
                  WHERE deleted_at IS NULL AND kind = 'expense') AS first,
            (SELECT sum(s.amount) FROM entries e
             JOIN entry_splits s ON s.entry_id = e.id AND s.deleted_at IS NULL
             WHERE s.category_id = ?1 AND e.deleted_at IS NULL
               AND e.occurred_on >= ?2 AND e.occurred_on < ?3) AS total''',
          variables: [
            Variable.withString(categoryId),
            Variable.withString(Day(month.year, month.month - 6, 1).iso),
            Variable.withString(month.iso),
          ],
        )
        .getSingle();
    final first = row.readNullable<String>('first');
    final total = row.readNullable<int>('total');
    if (first == null || total == null) return null;
    final since = Day.parse(first);
    final age = (month.year - since.year) * 12 + month.month - since.month;
    final months = age < 6 ? age : 6;
    return (amount: (2 * total + months) ~/ (2 * months), months: months);
  }

  Stream<bool> watchAlerts() =>
      (_db.select(_db.settings)..where((s) => s.key.equals(_alertsKey)))
          .watchSingleOrNull()
          .map((row) => row == null);

  Future<void> setAlerts(bool on) => on
      ? (_db.delete(_db.settings)..where((s) => s.key.equals(_alertsKey))).go()
      : _set(_alertsKey, 'off');

  /// Budgets of this month that reached 80% or 100% since the last call. What
  /// was reached is kept, so each is told once, and again only after the
  /// spending has gone back below. Reads figures: never call it while locked.
  Future<List<BudgetStatus>> newlyReached() => _db.transaction(() async {
    final today = Day.of(_clock());
    final month = Period.containing(PeriodKind.month, today).first;
    final before = await _levels(month);
    final budgets = await _month(today).get();
    final now = {
      for (final b in budgets)
        if (b.level > 0) b.id: b.level,
    };
    await _saveLevels(month, now);
    final off = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_alertsKey))).getSingleOrNull();
    if (off != null) return const [];
    return [
      for (final b in budgets)
        if (b.level > (before[b.id] ?? 0)) b,
    ];
  });

  /// Of another month: forgotten, every budget starts again on the 1st.
  Future<Map<String, int>> _levels(Day month) async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_levelsKey))).getSingleOrNull();
    if (row == null) return {};
    final saved = jsonDecode(row.value) as Map<String, Object?>;
    return saved['month'] == month.iso
        ? (saved['levels']! as Map).cast<String, int>()
        : {};
  }

  Future<void> _saveLevels(Day month, Map<String, int> levels) =>
      _set(_levelsKey, jsonEncode({'month': month.iso, 'levels': levels}));

  Future<void> _set(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
