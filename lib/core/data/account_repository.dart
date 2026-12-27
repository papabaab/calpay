import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';

export '../db/database.dart' show AccountKind;

class AccountInfo {
  const AccountInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.openingBalance,
    required this.openedOn,
    required this.archived,
    required this.balance,
  });
  final String id;
  final String name;
  final AccountKind kind;
  final int openingBalance;
  final Day openedOn;
  final bool archived;
  final int balance;
}

enum AccountProblem { name, amount, futureDate, afterFirstEntry }

/// The account breaks a rule. Nothing was saved.
class AccountRejected implements Exception {
  const AccountRejected(this.reason, {this.firstEntry});
  final AccountProblem reason;

  /// For [AccountProblem.afterFirstEntry]: the latest date allowed.
  final Day? firstEntry;
  @override
  String toString() => 'AccountRejected(${reason.name})';
}

class AccountRepository {
  AccountRepository(this._db, {this._clock = DateTime.now});
  final AppDatabase _db;
  final DateTime Function() _clock;

  /// In creation order, archived ones last.
  Stream<List<AccountInfo>> watchAll() => _db
      .customSelect(
        '''
        SELECT a.*, $balanceSql AS balance FROM accounts a
        WHERE a.deleted_at IS NULL ORDER BY a.archived, a.created_at, a.id''',
        readsFrom: {_db.accounts, _db.entries},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            AccountInfo(
              id: r.read('id'),
              name: r.read('name'),
              kind: AccountKind.values.byName(r.read('kind')),
              openingBalance: r.read('opening_balance'),
              openedOn: Day.parse(r.read('opened_on')),
              archived: r.read('archived'),
              balance: r.read('balance'),
            ),
        ],
      );

  /// Creates an account, or changes the one called [id]. The kind of an
  /// existing account never changes: a crypto account follows other rules.
  Future<void> save({
    String? id,
    required String name,
    required AccountKind kind,
    required int openingBalance,
    required Day openedOn,
    DateTime? createdAt,
  }) => _db.transaction(() async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60) {
      throw const AccountRejected(AccountProblem.name);
    }
    if (openingBalance.abs() > maxAmount) {
      throw const AccountRejected(AccountProblem.amount);
    }
    if (openedOn.isAfter(Day.of(_clock()))) {
      throw const AccountRejected(AccountProblem.futureDate);
    }
    final values = AccountsCompanion(
      name: Value(clean),
      openingBalance: Value(openingBalance),
      openedOn: Value(openedOn),
      updatedAt: Value(_clock().toUtc()),
    );
    if (id == null) {
      await _db
          .into(_db.accounts)
          .insert(
            values.copyWith(
              kind: Value(kind),
              createdAt: Value.absentIfNull(createdAt),
            ),
          );
      return;
    }
    final row = await _db
        .customSelect(
          '''
          SELECT min(occurred_on) AS d FROM entries
          WHERE deleted_at IS NULL AND (account_id = ?1 OR to_account_id = ?1)''',
          variables: [Variable.withString(id)],
        )
        .getSingle();
    final first = row.readNullable<String>('d');
    if (first != null && openedOn.isAfter(Day.parse(first))) {
      throw AccountRejected(
        AccountProblem.afterFirstEntry,
        firstEntry: Day.parse(first),
      );
    }
    await _write(id, values);
  });

  /// All or nothing, opened today: stopped half way, the first launch would
  /// continue with missing accounts.
  Future<void> createFirst(
    List<({String name, AccountKind kind, int openingBalance})> accounts,
  ) => _db.transaction(() async {
    final now = _clock();
    for (final (i, a) in accounts.indexed) {
      await save(
        name: a.name,
        kind: a.kind,
        openingBalance: a.openingBalance,
        openedOn: Day.of(now),
        // The list follows the creation date, so each gets its own.
        createdAt: now.toUtc().add(Duration(milliseconds: i)),
      );
    }
  });

  /// An archived account leaves the forms. Its past entries stay.
  Future<void> setArchived(String id, bool archived) => _write(
    id,
    AccountsCompanion(
      archived: Value(archived),
      updatedAt: Value(_clock().toUtc()),
    ),
  );

  Future<void> _write(String id, AccountsCompanion values) =>
      (_db.update(_db.accounts)..where((a) => a.id.equals(id))).write(values);
}
