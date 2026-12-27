import 'package:drift/drift.dart';

import '../db/database.dart';
import '../money/money.dart';
import '../money/period.dart';

export '../db/database.dart'
    show EntryKind, EntrySource, CategoryKind, BuiltInCategory;

/// All quick add needs to offer an account or a category.
typedef NamedItem = ({String id, String name});

/// Part of an entry that belongs to one category. No category: "À classer".
typedef Split = ({String? categoryId, int amount});

/// What was paid in another currency, and the rate used that day.
typedef ForeignAmount = ({Currency currency, int amount, int rateMicros});

typedef DayFlow = ({Day day, int moneyIn, int moneyOut});

typedef CategoryTotal = ({
  String id,
  String name,
  CategoryKind kind,
  int amount,
});

enum Rejection {
  amount,
  splits,
  category,
  futureDate,
  beforeOpening,
  account,
  sameAccount,
  fee,
  foreign,
  notFound,
}

/// The entry breaks a money rule. Nothing was saved.
class EntryRejected implements Exception {
  const EntryRejected(this.reason, {this.accountId});
  final Rejection reason;

  /// The account that was not open yet, for [Rejection.beforeOpening].
  final String? accountId;
  @override
  String toString() => 'EntryRejected(${reason.name})';
}

/// What the owner typed: an expense, an income or a transfer.
class EntryDraft {
  const EntryDraft({
    required this.kind,
    required this.accountId,
    required this.amount,
    required this.occurredOn,
    this.toAccountId,
    this.fee = 0,
    this.splits = const [],
    this.foreign,
    this.merchant,
    this.note,
    this.source = EntrySource.manual,
  });
  final EntryKind kind;
  final String accountId;

  /// Always in FCFA, even when [foreign] is set.
  final int amount;
  final Day occurredOn;

  /// Transfers only.
  final String? toAccountId;
  final int fee;

  /// Empty: the whole amount goes to "À classer".
  final List<Split> splits;
  final ForeignAmount? foreign;
  final String? merchant;
  final String? note;
  final EntrySource source;

  /// How much this entry changes the balance of [account].
  int effectOn(String account) => switch (kind) {
    EntryKind.income => account == accountId ? amount : 0,
    EntryKind.expense => account == accountId ? -amount : 0,
    EntryKind.transfer =>
      (account == toAccountId ? amount : 0) -
          (account == accountId ? amount + fee : 0),
    EntryKind.revaluation => account == accountId ? amount : 0,
  };
}

/// One line of the entry list.
class EntryLine {
  const EntryLine({
    required this.id,
    required this.kind,
    required this.amount,
    required this.occurredOn,
    required this.account,
    this.toAccount,
    this.feeOfId,
    this.categories,
    this.merchant,
    this.note,
  });
  final String id;
  final EntryKind kind;

  /// With a category filter, only the part in that category.
  final int amount;
  final Day occurredOn;
  final String account;
  final String? toAccount;
  final String? feeOfId;
  final String? categories;
  final String? merchant;
  final String? note;
}

class EntryRepository {
  EntryRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  static const _lastAccount = 'last_account';
  static String _lastRate(Currency c) => 'last_rate_${c.name}';

  Future<String?> _entryOfReceipt(String receiptId) async {
    final receipts = _db.receipts;
    final row =
        await (_db.selectOnly(receipts)
              ..addColumns([receipts.id, receipts.entryId])
              ..where(
                receipts.id.equals(receiptId) & receipts.deletedAt.isNull(),
              ))
            .getSingleOrNull();
    if (row == null) throw const EntryRejected(Rejection.notFound);
    return row.read(receipts.entryId);
  }

  /// Adds an entry, or replaces the one called [id], all or nothing. An entry
  /// that comes from [receiptId] is tied to it: when it already has one, that one
  /// is replaced, so a receipt never gives two. [receiptDone]: the AI has nothing
  /// more to say about it.
  Future<String> save(
    EntryDraft draft, {
    String? id,
    String? receiptId,
    bool receiptDone = true,
  }) => _db.transaction(() async {
    if (receiptId != null) {
      id = await _entryOfReceipt(receiptId) ?? id;
    }
    _checkAmounts(draft);
    await _checkDate(draft.accountId, draft.occurredOn);
    if (draft.toAccountId case final to?) {
      await _checkDate(to, draft.occurredOn);
    }

    final foreign = draft.foreign;
    final values = EntriesCompanion(
      accountId: Value(draft.accountId),
      toAccountId: Value(draft.toAccountId),
      amount: Value(draft.amount),
      originalAmount: Value(foreign?.amount),
      originalCurrency: Value(foreign?.currency.name),
      rateMicros: Value(foreign?.rateMicros),
      occurredOn: Value(draft.occurredOn),
      merchant: Value(_textOrNull(draft.merchant)),
      note: Value(_textOrNull(draft.note)),
      updatedAt: Value(_now),
    );
    final String entryId;
    if (id == null) {
      entryId = newId();
      await _db
          .into(_db.entries)
          .insert(
            values.copyWith(
              id: Value(entryId),
              kind: Value(draft.kind),
              source: Value(draft.source),
            ),
          );
    } else {
      entryId = id!;
      // The kind never changes, and a fee is edited through its transfer.
      final changed =
          await (_db.update(_db.entries)..where(
                (e) =>
                    e.id.equals(entryId) &
                    e.kind.equalsValue(draft.kind) &
                    e.feeOfId.isNull() &
                    e.deletedAt.isNull(),
              ))
              .write(values);
      if (changed != 1) throw const EntryRejected(Rejection.notFound);
    }

    if (receiptId != null) {
      await (_db.update(
        _db.receipts,
      )..where((r) => r.id.equals(receiptId))).write(
        ReceiptsCompanion(
          entryId: Value(entryId),
          // Otherwise as it is: it may have been read in the meantime.
          status: receiptDone
              ? const Value(ReceiptStatus.applied)
              : const Value.absent(),
          draftJson: receiptDone ? const Value(null) : const Value.absent(),
          updatedAt: Value(_now),
        ),
      );
    }

    if (draft.kind == EntryKind.transfer) {
      await _saveFee(entryId, draft);
    } else {
      await _saveSplits(
        entryId,
        draft.kind,
        draft.splits.isEmpty
            ? [(categoryId: null, amount: draft.amount)]
            : draft.splits,
      );
      // The rent does not change the account quick add offers first.
      if (id == null && draft.source != EntrySource.recurring) {
        await _remember(_lastAccount, draft.accountId);
      }
      if (foreign != null) {
        await _remember(_lastRate(foreign.currency), '${foreign.rateMicros}');
      }
    }
    return entryId;
  });

  /// Adds several entries, all or nothing.
  Future<void> saveAll(List<EntryDraft> drafts) => _db.transaction(() async {
    for (final d in drafts) {
      await save(d);
    }
  });

  void _checkAmounts(EntryDraft d) {
    bool valid(int amount) => amount > 0 && amount <= maxAmount;
    final transfer = d.kind == EntryKind.transfer;
    if (d.kind == EntryKind.revaluation) {
      throw ArgumentError('A revaluation is saved with setValue');
    }
    if (!valid(d.amount)) throw const EntryRejected(Rejection.amount);
    if (transfer != (d.toAccountId != null)) {
      throw const EntryRejected(Rejection.account);
    }
    if (d.toAccountId == d.accountId) {
      throw const EntryRejected(Rejection.sameAccount);
    }
    if (d.fee != 0 && !(transfer && valid(d.fee))) {
      throw const EntryRejected(Rejection.fee);
    }
    if (d.foreign case final f?) {
      if (transfer ||
          f.currency == Currency.xof ||
          !valid(f.amount) ||
          !valid(f.rateMicros)) {
        throw const EntryRejected(Rejection.foreign);
      }
    }
    if (d.splits.isNotEmpty &&
        (transfer || !splitsMatch(d.amount, d.splits.map((s) => s.amount)))) {
      throw const EntryRejected(Rejection.splits);
    }
  }

  Future<void> _checkDate(String accountId, Day day) async {
    // Only the date is read: this also runs while the app is locked.
    final accounts = _db.accounts;
    final row =
        await (_db.selectOnly(accounts)
              ..addColumns([accounts.openedOn])
              ..where(
                accounts.id.equals(accountId) & accounts.deletedAt.isNull(),
              ))
            .getSingleOrNull();
    if (row == null) throw const EntryRejected(Rejection.account);
    final openedOn = row.readWithConverter(accounts.openedOn)!;
    if (day.isAfter(Day.of(_clock()))) {
      throw const EntryRejected(Rejection.futureDate);
    }
    if (day.isBefore(openedOn)) {
      throw EntryRejected(Rejection.beforeOpening, accountId: accountId);
    }
  }

  Future<void> _saveSplits(
    String entryId,
    EntryKind kind,
    List<Split> parts,
  ) async {
    await (_db.update(
      _db.entrySplits,
    )..where((s) => s.entryId.equals(entryId) & s.deletedAt.isNull())).write(
      EntrySplitsCompanion(deletedAt: Value(_now), updatedAt: Value(_now)),
    );
    for (final part in parts) {
      await _db
          .into(_db.entrySplits)
          .insert(
            EntrySplitsCompanion.insert(
              entryId: entryId,
              categoryId: await _categoryFor(kind, part.categoryId),
              amount: part.amount,
            ),
          );
    }
  }

  Future<void> _saveFee(String transferId, EntryDraft draft) async {
    final entries = _db.entries;
    final old =
        await (_db.select(entries)..where(
              (e) => e.feeOfId.equals(transferId) & e.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (draft.fee == 0) {
      if (old == null) return;
      // Unlinked, so that undoing a later deletion does not bring it back.
      await (_db.update(entries)..where((e) => e.id.equals(old.id))).write(
        EntriesCompanion(
          feeOfId: const Value(null),
          deletedAt: Value(_now),
          updatedAt: Value(_now),
        ),
      );
      return;
    }
    final values = EntriesCompanion(
      accountId: Value(draft.accountId),
      amount: Value(draft.fee),
      occurredOn: Value(draft.occurredOn),
      updatedAt: Value(_now),
    );
    final feeId = old?.id ?? newId();
    if (old == null) {
      await _db
          .into(entries)
          .insert(
            values.copyWith(
              id: Value(feeId),
              kind: const Value(EntryKind.expense),
              feeOfId: Value(transferId),
              source: Value(draft.source),
            ),
          );
    } else {
      await (_db.update(
        entries,
      )..where((e) => e.id.equals(feeId))).write(values);
    }
    await _saveSplits(feeId, EntryKind.expense, [
      (categoryId: BuiltInCategory.fees, amount: draft.fee),
    ]);
  }

  Future<String> _categoryFor(EntryKind kind, String? categoryId) async {
    final expense = kind == EntryKind.expense;
    if (categoryId == null) {
      return expense
          ? BuiltInCategory.toSortExpense
          : BuiltInCategory.toSortIncome;
    }
    final categories = _db.categories;
    final wanted = expense ? CategoryKind.expense : CategoryKind.income;
    final row =
        await (_db.selectOnly(categories)
              ..addColumns([categories.id])
              ..where(
                categories.id.equals(categoryId) &
                    categories.kind.equalsValue(wanted) &
                    categories.deletedAt.isNull(),
              ))
            .getSingleOrNull();
    if (row == null) throw const EntryRejected(Rejection.category);
    return categoryId;
  }

  /// What was saved, to fill the form again.
  Future<EntryDraft> load(String id) async {
    final e = await (_db.select(
      _db.entries,
    )..where((e) => e.id.equals(id) & e.deletedAt.isNull())).getSingleOrNull();
    if (e == null) throw const EntryRejected(Rejection.notFound);
    final splits =
        await (_db.select(_db.entrySplits)
              ..where((s) => s.entryId.equals(id) & s.deletedAt.isNull())
              ..orderBy([(s) => OrderingTerm.asc(s.rowId)]))
            .get();
    final fee =
        await (_db.select(_db.entries)
              ..where((f) => f.feeOfId.equals(id) & f.deletedAt.isNull()))
            .getSingleOrNull();
    return EntryDraft(
      kind: e.kind,
      accountId: e.accountId,
      toAccountId: e.toAccountId,
      amount: e.amount,
      fee: fee?.amount ?? 0,
      occurredOn: e.occurredOn,
      splits: [
        for (final s in splits) (categoryId: s.categoryId, amount: s.amount),
      ],
      foreign: e.originalCurrency == null
          ? null
          : (
              currency: Currency.values.byName(e.originalCurrency!),
              amount: e.originalAmount!,
              rateMicros: e.rateMicros!,
            ),
      merchant: e.merchant,
      note: e.note,
      source: e.source,
    );
  }

  /// Also deletes the fee of a transfer. [restore] undoes it.
  Future<void> delete(String id) => _setDeleted(id, _now);

  Future<void> restore(String id) => _db.transaction(() async {
    final e =
        await (_db.select(_db.entries)
              ..where((e) => e.id.equals(id) & e.deletedAt.isNotNull()))
            .getSingleOrNull();
    if (e == null) throw const EntryRejected(Rejection.notFound);
    // The opening date may have moved since the deletion.
    await _checkDate(e.accountId, e.occurredOn);
    if (e.toAccountId case final to?) await _checkDate(to, e.occurredOn);
    await _setDeleted(id, null);
  });

  Future<void> _setDeleted(String id, DateTime? at) =>
      (_db.update(_db.entries)..where(
            (e) =>
                (e.id.equals(id) & e.feeOfId.isNull()) | e.feeOfId.equals(id),
          ))
          .write(
            EntriesCompanion(deletedAt: Value(at), updatedAt: Value(_now)),
          );

  /// Records the current value of a crypto account. The difference with its
  /// balance is a revaluation, which is not cashflow.
  Future<void> setValue(String accountId, int value) =>
      _db.transaction(() async {
        if (value < 0 || value > maxAmount) {
          throw const EntryRejected(Rejection.amount);
        }
        final account =
            await (_db.select(_db.accounts)..where(
                  (a) =>
                      a.id.equals(accountId) &
                      a.kind.equalsValue(AccountKind.crypto) &
                      a.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (account == null) throw const EntryRejected(Rejection.account);
        final row = await _db
            .customSelect(
              'SELECT $balanceSql AS b FROM accounts a WHERE a.id = ?1',
              variables: [Variable.withString(accountId)],
            )
            .getSingle();
        final change = value - row.read<int>('b');
        if (change == 0) return;
        await _db
            .into(_db.entries)
            .insert(
              EntriesCompanion.insert(
                kind: EntryKind.revaluation,
                accountId: accountId,
                amount: change,
                occurredOn: Day.of(_clock()),
                source: EntrySource.manual,
              ),
            );
      });

  /// The last rate typed for [currency], in micros.
  Future<int?> lastRate(Currency currency) async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_lastRate(currency)))).getSingleOrNull();
    return row == null ? null : int.parse(row.value);
  }

  /// Income and expenses of each day that has some. Transfers and revaluations
  /// are not cashflow.
  Stream<List<DayFlow>> watchDays(Period period) => _db
      .customSelect(
        '''
        SELECT occurred_on AS d,
               coalesce(sum(CASE kind WHEN 'income' THEN amount END), 0) AS i,
               coalesce(sum(CASE kind WHEN 'expense' THEN amount END), 0) AS o
        FROM entries
        WHERE deleted_at IS NULL AND occurred_on BETWEEN ?1 AND ?2
          AND kind IN ('income', 'expense')
        GROUP BY occurred_on ORDER BY occurred_on''',
        variables: _bounds(period),
        readsFrom: {_db.entries},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            (
              day: Day.parse(r.read('d')),
              moneyIn: r.read<int>('i'),
              moneyOut: r.read<int>('o'),
            ),
        ],
      );

  /// Expenses and income by category, largest first.
  Stream<List<CategoryTotal>> watchCategoryTotals(Period period) => _db
      .customSelect(
        '''
        SELECT c.id, c.name, c.kind, sum(s.amount) AS total
        FROM entries e
        JOIN entry_splits s ON s.entry_id = e.id AND s.deleted_at IS NULL
        JOIN categories c ON c.id = s.category_id
        WHERE e.deleted_at IS NULL AND e.occurred_on BETWEEN ?1 AND ?2
        GROUP BY c.id ORDER BY total DESC, c.name''',
        variables: _bounds(period),
        readsFrom: {_db.entries, _db.entrySplits, _db.categories},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            (
              id: r.read('id'),
              name: r.read('name'),
              kind: CategoryKind.values.byName(r.read('kind')),
              amount: r.read('total'),
            ),
        ],
      );

  /// The newest [limit] entries of [period], in one category or in all.
  Stream<List<EntryLine>> watchLines(
    Period period, {
    String? categoryId,
    required int limit,
  }) => _db
      .customSelect(
        '''
        SELECT e.id, e.kind, e.occurred_on, e.merchant, e.note, e.fee_of_id,
               a.name AS account, b.name AS to_account,
               CASE WHEN ?3 IS NULL THEN e.amount ELSE (
                 SELECT sum(s.amount) FROM entry_splits s
                 WHERE s.entry_id = e.id AND s.category_id = ?3
                   AND s.deleted_at IS NULL) END AS amount,
               (SELECT group_concat(c.name, ', ') FROM entry_splits s
                JOIN categories c ON c.id = s.category_id
                WHERE s.entry_id = e.id AND s.deleted_at IS NULL) AS categories
        FROM entries e
        JOIN accounts a ON a.id = e.account_id
        LEFT JOIN accounts b ON b.id = e.to_account_id
        WHERE e.deleted_at IS NULL AND e.occurred_on BETWEEN ?1 AND ?2
          AND (?3 IS NULL OR EXISTS (
            SELECT 1 FROM entry_splits s WHERE s.entry_id = e.id
              AND s.category_id = ?3 AND s.deleted_at IS NULL))
        ORDER BY e.occurred_on DESC, e.created_at DESC, e.rowid DESC
        LIMIT ?4''',
        variables: [
          ..._bounds(period),
          Variable(categoryId),
          Variable.withInt(limit),
        ],
        readsFrom: {_db.entries, _db.entrySplits, _db.accounts, _db.categories},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            EntryLine(
              id: r.read('id'),
              kind: EntryKind.values.byName(r.read('kind')),
              amount: r.read('amount'),
              occurredOn: Day.parse(r.read('occurred_on')),
              account: r.read('account'),
              toAccount: r.readNullable('to_account'),
              feeOfId: r.readNullable('fee_of_id'),
              categories: r.readNullable('categories'),
              merchant: r.readNullable('merchant'),
              note: r.readNullable('note'),
            ),
        ],
      );

  /// Names only: this is what quick add may read while the app is locked.
  /// The last used account comes first.
  Stream<List<NamedItem>> watchAccountNames() => _db
      .customSelect(
        '''
        SELECT a.id, a.name FROM accounts a
        LEFT JOIN settings s ON s.key = '$_lastAccount' AND s.value = a.id
        WHERE a.deleted_at IS NULL AND NOT a.archived AND a.kind <> 'crypto'
        ORDER BY s.value IS NULL, a.created_at, a.id''',
        readsFrom: {_db.accounts, _db.settings},
      )
      .watch()
      .map(_names);

  Stream<List<NamedItem>> watchExpenseCategoryNames() => _db
      .customSelect(
        '''
        SELECT c.id, c.name FROM categories c
        WHERE c.deleted_at IS NULL AND NOT c.archived AND c.kind = 'expense'
          AND c.id NOT IN ('${BuiltInCategory.toSortExpense}', '${BuiltInCategory.fees}')
        ORDER BY ${categoryPlace('c.id')} NULLS LAST, c.created_at, c.id''',
        readsFrom: {_db.categories, _db.settings},
      )
      .watch()
      .map(_names);

  static List<NamedItem> _names(List<QueryRow> rows) => [
    for (final r in rows) (id: r.read('id'), name: r.read('name')),
  ];

  static List<Variable> _bounds(Period p) => [
    Variable.withString(p.first.iso),
    Variable.withString(p.last.iso),
  ];

  DateTime get _now => _clock().toUtc();

  static String? _textOrNull(String? text) {
    final clean = text?.trim() ?? '';
    return clean.isEmpty ? null : clean;
  }

  Future<void> _remember(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
