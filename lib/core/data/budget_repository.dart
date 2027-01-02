import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';

/// A category and its budget during one of its periods.
class BudgetStatus {
  const BudgetStatus({
    required this.id,
    required this.name,
    required this.limit,
    required this.spent,
    required this.period,
    this.before = 0,
  });
  final String id;
  final String name;

  /// Zero: no budget.
  final int limit;

  /// [before] included.
  final int spent;
  final Period period;

  /// Spent before the period, and counted in it at the owner's request.
  final int before;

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

  /// Every category that can have a budget, with the one that runs on [day].
  /// Without a budget, the month is shown.
  Stream<List<BudgetStatus>> watch(Day day) => _on(day).watch();

  /// The budgets of today, or those at the end of a [month] gone by.
  Stream<List<BudgetStatus>> watchIn(Period month) {
    final today = Day.of(_clock());
    return watch(month.contains(today) ? today : month.last);
  }

  Selectable<BudgetStatus> _on(Day day) {
    final periods = [
      for (final k in PeriodKind.values) Period.containing(k, day),
    ];
    return _db
        .customSelect(
          '''
          WITH p (kind, first, last) AS (
            VALUES ${periods.map((_) => '(?, ?, ?)').join(', ')})
          SELECT c.id, c.name, p.kind, coalesce(b.monthly_limit, 0) AS budget,
                 CASE WHEN b.from_month >= p.first THEN b.spent_before ELSE 0
                 END AS before,
                 (SELECT coalesce(sum(s.amount), 0) FROM entries e
                  JOIN entry_splits s
                    ON s.entry_id = e.id AND s.deleted_at IS NULL
                  WHERE e.deleted_at IS NULL AND s.category_id = c.id
                    AND e.occurred_on BETWEEN p.first AND p.last) AS spent
          FROM categories c
          LEFT JOIN budgets b ON b.category_id = c.id AND b.from_month = (
            SELECT max(from_month) FROM budgets
            WHERE category_id = c.id AND from_month <= ?)
          JOIN p ON p.kind = coalesce(b.period, 'month')
          WHERE c.deleted_at IS NULL AND NOT c.archived AND c.kind = 'expense'
            AND c.id <> '${BuiltInCategory.toSortExpense}'
          ORDER BY ${categoryPlace('c.id')} NULLS LAST, c.created_at, c.id''',
          variables: [
            for (final p in periods) ...[
              Variable.withString(p.kind.name),
              Variable.withString(p.first.iso),
              Variable.withString(p.last.iso),
            ],
            Variable.withString(day.iso),
          ],
          readsFrom: {
            _db.categories,
            _db.budgets,
            _db.entries,
            _db.entrySplits,
            _db.settings,
          },
        )
        .map((r) {
          final before = r.read<int>('before');
          return BudgetStatus(
            id: r.read('id'),
            name: r.read('name'),
            limit: r.read('budget'),
            spent: r.read<int>('spent') + before,
            period: Period.containing(
              PeriodKind.values.byName(r.read('kind')),
              day,
            ),
            before: before,
          );
        });
  }

  /// Sets the budget from today on, the period under way included. The periods
  /// gone by keep theirs. Zero removes it. [before] was spent earlier, and
  /// counts in the period under way only.
  Future<void> set(
    String categoryId,
    int limit, {
    PeriodKind period = PeriodKind.month,
    int before = 0,
  }) => _db.transaction(() async {
    if (limit < 0 || limit > maxAmount) throw ArgumentError('limit');
    if (before < 0 || before > maxAmount) throw ArgumentError('before');
    if (period == PeriodKind.day) throw ArgumentError('period');
    final today = Day.of(_clock());
    final values = BudgetsCompanion(
      amount: Value(limit),
      period: Value(period),
      spentBefore: Value(before),
      updatedAt: Value(_clock().toUtc()),
    );
    final changed =
        await (_db.update(_db.budgets)..where(
              (b) =>
                  b.categoryId.equals(categoryId) &
                  b.startsOn.equalsValue(today),
            ))
            .write(values);
    if (changed == 0) {
      await _db
          .into(_db.budgets)
          .insert(
            values.copyWith(
              categoryId: Value(categoryId),
              startsOn: Value(today),
            ),
          );
    }
    // The owner has just seen where this budget stands: no warning about it.
    final levels = await _levels();
    final status = (await _on(today).get()).where((b) => b.id == categoryId);
    levels.remove(categoryId);
    for (final b in status) {
      levels[categoryId] = (b.period.first.iso, b.level);
    }
    await _saveLevels(levels);
  });

  /// Average spending of a [period] in this category, over the last six full
  /// ones, or fewer when the data is more recent. Null: nothing to show.
  Future<({int amount, int count})?> average(
    String categoryId, [
    PeriodKind period = PeriodKind.month,
  ]) async {
    final row = await _db
        .customSelect(
          '''
          SELECT min(occurred_on) AS first FROM entries
          WHERE deleted_at IS NULL AND kind = 'expense' ''',
          readsFrom: {_db.entries},
        )
        .getSingle();
    final first = row.readNullable<String>('first');
    if (first == null) return null;
    final current = Period.containing(period, Day.of(_clock()));
    var oldest = current;
    var count = 0;
    while (count < 6 && oldest.first.isAfter(Day.parse(first))) {
      oldest = oldest.previous;
      count++;
    }
    final total = await _spent(categoryId, oldest.first, current.first);
    if (total == 0) return null;
    return (amount: (2 * total + count) ~/ (2 * count), count: count);
  }

  /// Spent in this category from [since] to the day before the [period] under
  /// way.
  Future<int> spentBefore(String categoryId, PeriodKind period, Day since) =>
      _spent(
        categoryId,
        since,
        Period.containing(period, Day.of(_clock())).first,
      );

  /// [end] is left out.
  Future<int> _spent(String categoryId, Day first, Day end) async {
    final row = await _db
        .customSelect(
          '''
          SELECT coalesce(sum(s.amount), 0) AS total FROM entries e
          JOIN entry_splits s ON s.entry_id = e.id AND s.deleted_at IS NULL
          WHERE s.category_id = ?1 AND e.deleted_at IS NULL
            AND e.occurred_on >= ?2 AND e.occurred_on < ?3''',
          variables: [
            Variable.withString(categoryId),
            Variable.withString(first.iso),
            Variable.withString(end.iso),
          ],
        )
        .getSingle();
    return row.read('total');
  }

  Stream<bool> watchAlerts() =>
      (_db.select(_db.settings)..where((s) => s.key.equals(_alertsKey)))
          .watchSingleOrNull()
          .map((row) => row == null);

  Future<void> setAlerts(bool on) => on
      ? (_db.delete(_db.settings)..where((s) => s.key.equals(_alertsKey))).go()
      : _set(_alertsKey, 'off');

  /// Budgets under way that reached 80% or 100% since the last call. What
  /// was reached is kept, so each is told once, and again only after the
  /// spending has gone back below. Reads figures: never call it while locked.
  Future<List<BudgetStatus>> newlyReached() => _db.transaction(() async {
    final before = await _levels();
    final budgets = await _on(Day.of(_clock())).get();
    await _saveLevels({
      for (final b in budgets)
        if (b.level > 0) b.id: (b.period.first.iso, b.level),
    });
    final off = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_alertsKey))).getSingleOrNull();
    if (off != null) return const [];
    return [
      for (final b in budgets)
        if (b.level >
            switch (before[b.id]) {
              (final start, final level) when start == b.period.first.iso =>
                level,
              _ => 0, // a new period starts again from nothing
            })
          b,
    ];
  });

  /// What each budget had reached, with the first day of that period.
  Future<Map<String, (String, int)>> _levels() async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_levelsKey))).getSingleOrNull();
    if (row == null) return {};
    final saved = jsonDecode(row.value) as Map<String, Object?>;
    // Until version 19: one month for all, as {"month": ..., "levels": ...}.
    if (saved case {'month': final String month, 'levels': final Map levels}) {
      return {
        for (final e in levels.entries)
          e.key as String: (month, e.value as int),
      };
    }
    return {
      for (final MapEntry(:key, :value) in saved.entries)
        if (value case [final String start, final int level])
          key: (start, level),
    };
  }

  Future<void> _saveLevels(Map<String, (String, int)> levels) => _set(
    _levelsKey,
    jsonEncode({
      for (final MapEntry(:key, value: (start, level)) in levels.entries)
        key: [start, level],
    }),
  );

  Future<void> _set(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
