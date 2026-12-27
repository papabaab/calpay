import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';

/// A savings goal and the money set aside for it. That money stays in its
/// account (architecture 8.1).
class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.target,
    required this.date,
    required this.saved,
  });
  final String id;
  final String name;
  final int target;
  final Day date;
  final int saved;

  int get left => saved >= target ? 0 : target - saved;

  /// How much to set aside each month from [today] on.
  int monthly(Day today) => suggestedMonthly(
    left: left,
    year: today.year,
    month: today.month,
    targetYear: date.year,
    targetMonth: date.month,
  );
}

/// More would be taken back than was set aside. Nothing was saved.
class NotEnoughSetAside implements Exception {
  const NotEnoughSetAside();
}

class GoalRepository {
  GoalRepository(this._db, {this._clock = DateTime.now});
  final AppDatabase _db;
  final DateTime Function() _clock;

  Day get _today => Day.of(_clock());
  DateTime get _now => _clock().toUtc();

  /// The closest date first.
  Stream<List<Goal>> watchAll() => _db
      .customSelect(
        '''
        SELECT g.id, g.name, g.target_amount, g.target_date,
          coalesce(sum(m.amount), 0) AS saved
        FROM savings_goals g
        LEFT JOIN goal_movements m
          ON m.goal_id = g.id AND m.deleted_at IS NULL
        WHERE g.deleted_at IS NULL
        GROUP BY g.id ORDER BY g.target_date, g.created_at, g.id''',
        readsFrom: {_db.savingsGoals, _db.goalMovements},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            Goal(
              id: r.read('id'),
              name: r.read('name'),
              target: r.read('target_amount'),
              date: Day.parse(r.read('target_date')),
              saved: r.read('saved'),
            ),
        ],
      );

  /// Creates a goal, or changes the one called [id].
  Future<void> save({
    String? id,
    required String name,
    required int target,
    required Day date,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60) throw ArgumentError('name');
    if (target <= 0 || target > maxAmount) throw ArgumentError('target');
    final values = SavingsGoalsCompanion(
      name: Value(clean),
      targetAmount: Value(target),
      targetDate: Value(date),
      updatedAt: Value(_now),
    );
    await (id == null
        ? _db.into(_db.savingsGoals).insert(values)
        : _write(id, values));
  }

  /// What was set aside for it is available again.
  Future<void> delete(String id) =>
      _write(id, SavingsGoalsCompanion(deletedAt: Value(_now)));

  Future<void> restore(String id) =>
      _write(id, const SavingsGoalsCompanion(deletedAt: Value(null)));

  Future<void> _write(String id, SavingsGoalsCompanion values) =>
      (_db.update(_db.savingsGoals)..where((g) => g.id.equals(id))).write(
        values.copyWith(updatedAt: Value(_now)),
      );

  /// Sets [amount] aside today or, below zero, takes it back. Returns the
  /// movement, for [undoMove].
  Future<String> move(String goalId, int amount) => _db.transaction(() async {
    if (amount == 0 || amount.abs() > maxAmount) throw ArgumentError('amount');
    final id = newId();
    await _db
        .into(_db.goalMovements)
        .insert(
          GoalMovementsCompanion.insert(
            id: Value(id),
            goalId: goalId,
            amount: amount,
            movedOn: _today,
          ),
        );
    await _checkSaved(goalId);
    return id;
  });

  Future<void> undoMove(String id) => _db.transaction(() async {
    final rows =
        await (_db.update(
          _db.goalMovements,
        )..where((m) => m.id.equals(id))).writeReturning(
          GoalMovementsCompanion(
            deletedAt: Value(_now),
            updatedAt: Value(_now),
          ),
        );
    await _checkSaved(rows.single.goalId);
  });

  /// Below zero, the whole transaction is cancelled.
  Future<void> _checkSaved(String goalId) async {
    final row = await _db
        .customSelect(
          'SELECT coalesce(sum(amount), 0) AS saved FROM goal_movements '
          'WHERE goal_id = ? AND deleted_at IS NULL',
          variables: [Variable.withString(goalId)],
        )
        .getSingle();
    if (row.read<int>('saved') < 0) throw const NotEnoughSetAside();
  }
}
