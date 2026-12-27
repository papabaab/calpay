import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';
import 'entry_repository.dart';

export '../money/period.dart' show Frequency;

/// What the owner typed for a recurring expense or income.
class RuleDraft {
  const RuleDraft({
    required this.kind,
    required this.label,
    required this.accountId,
    required this.amount,
    required this.frequency,
    required this.next,
    this.categoryId,
  });
  final EntryKind kind;
  final String label;
  final String accountId;

  /// Null: "À classer".
  final String? categoryId;
  final int amount;
  final Frequency frequency;

  /// The next due date, today or later.
  final Day next;
}

/// Everything due on one day, by name.
typedef DueDay = ({Day day, List<String> labels});

typedef RecurringRule = ({String id, RuleDraft draft});

/// A due date the owner has not answered yet. It changes no balance.
class PendingItem {
  const PendingItem({
    required this.id,
    required this.label,
    required this.kind,
    required this.amount,
    required this.dueOn,
    required this.account,
  });
  final String id;
  final String label;
  final EntryKind kind;
  final int amount;
  final Day dueOn;
  final String account;
}

class RecurringRepository {
  RecurringRepository(this._db, this._entries, {this._clock = DateTime.now});
  final AppDatabase _db;
  final EntryRepository _entries;
  final DateTime Function() _clock;

  Day get _today => Day.of(_clock());
  DateTime get _now => _clock().toUtc();

  /// Every active rule, the closest due date after [today] first.
  Stream<List<RecurringRule>> watchRules(Day today) =>
      (_db.select(
        _db.recurringRules,
      )..where((r) => r.deletedAt.isNull())).watch().map(
        (rows) => [
          for (final r in rows)
            (
              id: r.id,
              draft: RuleDraft(
                kind: r.kind,
                label: r.label,
                accountId: r.accountId,
                categoryId: r.categoryId,
                amount: r.amount,
                frequency: r.frequency,
                next: _nextAfter(r, today),
              ),
            ),
        ]..sort((a, b) => a.draft.next.iso.compareTo(b.draft.next.iso)),
      );

  /// What is due after [today], within a year, for the reminders.
  Stream<List<DueDay>> watchDueDays(Day today) =>
      (_db.select(_db.recurringRules)
            ..where((r) => r.deletedAt.isNull())
            ..orderBy([(r) => OrderingTerm.asc(r.createdAt)]))
          .watch()
          .map((rules) {
            final end = Day(today.year + 1, today.month, today.day);
            final days = <Day, List<String>>{};
            for (final r in rules) {
              for (var n = 0; ; n++) {
                final due = r.frequency.due(r.startsOn, n);
                if (due.isAfter(end)) break;
                if (due.isAfter(today)) (days[due] ??= []).add(r.label);
              }
            }
            return [
              for (final day
                  in days.keys.toList()..sort((a, b) => a.iso.compareTo(b.iso)))
                (day: day, labels: days[day]!),
            ];
          });

  /// Due dates still to answer, the oldest first. One after [today] can only
  /// come from a phone clock that was wrong: it waits for its day.
  Stream<List<PendingItem>> watchPending(Day today) => _db
      .customSelect(
        '''
        SELECT o.id, o.due_on, r.label, r.kind, r.amount, a.name AS account
        FROM occurrences o
        JOIN recurring_rules r ON r.id = o.rule_id AND r.deleted_at IS NULL
        JOIN accounts a ON a.id = r.account_id
        WHERE o.status = 'pending' AND o.due_on <= ?1
        ORDER BY o.due_on, r.created_at, r.id''',
        variables: [Variable.withString(today.iso)],
        readsFrom: {_db.occurrences, _db.recurringRules, _db.accounts},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            PendingItem(
              id: r.read('id'),
              label: r.read('label'),
              kind: EntryKind.values.byName(r.read('kind')),
              amount: r.read('amount'),
              dueOn: Day.parse(r.read('due_on')),
              account: r.read('account'),
            ),
        ],
      );

  /// Adds the missing due dates of every rule, up to today. Running it again
  /// adds nothing. Reads figures: never call it while locked.
  Future<void> createDue() => _db.transaction(() async {
    final rules = await (_db.select(
      _db.recurringRules,
    )..where((r) => r.deletedAt.isNull())).get();
    if (rules.isEmpty) return;
    final known = {
      for (final o in await _db.select(_db.occurrences).get())
        (o.ruleId, o.dueOn),
    };
    final today = _today;
    for (final rule in rules) {
      for (var n = 0; ; n++) {
        final due = rule.frequency.due(rule.startsOn, n);
        if (due.isAfter(today)) break;
        if (known.contains((rule.id, due))) continue;
        await _db
            .into(_db.occurrences)
            .insert(
              OccurrencesCompanion.insert(
                ruleId: rule.id,
                dueOn: due,
                status: OccurrenceStatus.pending,
              ),
            );
      }
    }
  });

  /// Adds a rule, or changes the one called [id]. The form checks the fields
  /// first. Throws [ArgumentError] if it did not.
  Future<void> save(RuleDraft draft, {String? id}) => _db.transaction(() async {
    final label = draft.label.trim();
    if (label.isEmpty || label.length > 60) throw ArgumentError('label');
    if (draft.amount <= 0 || draft.amount > maxAmount) {
      throw ArgumentError('amount');
    }
    final values = RecurringRulesCompanion(
      label: Value(label),
      accountId: Value(draft.accountId),
      categoryId: Value(
        draft.categoryId ??
            (draft.kind == EntryKind.expense
                ? BuiltInCategory.toSortExpense
                : BuiltInCategory.toSortIncome),
      ),
      amount: Value(draft.amount),
      frequency: Value(draft.frequency),
      updatedAt: Value(_now),
    );
    if (id == null) {
      _checkNext(draft.next);
      await _db
          .into(_db.recurringRules)
          .insert(
            values.copyWith(
              kind: Value(draft.kind),
              startsOn: Value(draft.next),
            ),
          );
    } else {
      // Dates due under the old rhythm are not lost.
      await createDue();
      final old = await (_db.select(
        _db.recurringRules,
      )..where((r) => r.id.equals(id) & r.deletedAt.isNull())).getSingle();
      // Unless the owner moves it, the first date stays: it knows that a rule
      // shown on 28 February is really for the 31st.
      final moved =
          draft.frequency != old.frequency ||
          draft.next != _nextAfter(old, _today);
      if (moved) _checkNext(draft.next);
      await (_db.update(_db.recurringRules)..where((r) => r.id.equals(id)))
          .write(moved ? values.copyWith(startsOn: Value(draft.next)) : values);
    }
    await createDue();
  });

  void _checkNext(Day next) {
    if (next.isBefore(_today)) throw ArgumentError('next');
  }

  Day _nextAfter(RecurringRuleRow rule, Day today) {
    for (var n = 0; ; n++) {
      final due = rule.frequency.due(rule.startsOn, n);
      if (due.isAfter(today)) return due;
    }
  }

  /// Stops the rule. What still waits goes with it, past entries stay.
  /// [restore] undoes it.
  Future<void> delete(String id) => _setDeleted(id, _now);

  Future<void> restore(String id) => _db.transaction(() async {
    await _setDeleted(id, null);
    await createDue();
  });

  Future<void> _setDeleted(String id, DateTime? at) =>
      (_db.update(_db.recurringRules)..where((r) => r.id.equals(id))).write(
        RecurringRulesCompanion(deletedAt: Value(at), updatedAt: Value(_now)),
      );

  /// Records the entry, with the amount and the date of the rule unless the
  /// owner gives others.
  Future<void> confirm(String id, {int? amount, Day? day}) =>
      _db.transaction(() async {
        final (due, rule) = await _find(id);
        final paid = amount ?? rule.amount;
        final entryId = await _entries.save(
          EntryDraft(
            kind: rule.kind,
            accountId: rule.accountId,
            amount: paid,
            occurredOn: day ?? due.dueOn,
            splits: [(categoryId: rule.categoryId, amount: paid)],
            note: rule.label,
            source: EntrySource.recurring,
          ),
        );
        await _answer(id, OccurrenceStatus.confirmed, entryId);
      });

  Future<void> skip(String id) => _db.transaction(() async {
    await _find(id);
    await _answer(id, OccurrenceStatus.skipped, null);
  });

  /// Takes the answer back. The entry it had recorded goes away.
  Future<void> undo(String id) => _db.transaction(() async {
    final item = await (_db.select(
      _db.occurrences,
    )..where((o) => o.id.equals(id))).getSingle();
    if (item.entryId case final entry?) await _entries.delete(entry);
    await _answer(id, OccurrenceStatus.pending, null);
  });

  /// Throws when it was already answered: a double tap records one entry.
  Future<(Occurrence, RecurringRuleRow)> _find(String id) async {
    final (rules, items) = (_db.recurringRules, _db.occurrences);
    final row =
        await (_db.select(items).join([
              innerJoin(rules, rules.id.equalsExp(items.ruleId)),
            ])..where(
              items.id.equals(id) &
                  items.status.equalsValue(OccurrenceStatus.pending) &
                  rules.deletedAt.isNull(),
            ))
            .getSingle();
    return (row.readTable(items), row.readTable(rules));
  }

  Future<void> _answer(String id, OccurrenceStatus status, String? entryId) =>
      (_db.update(_db.occurrences)..where((o) => o.id.equals(id))).write(
        OccurrencesCompanion(
          status: Value(status),
          entryId: Value(entryId),
          updatedAt: Value(_now),
        ),
      );
}
