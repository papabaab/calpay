import 'package:drift/drift.dart';

import '../db/database.dart';

export '../db/database.dart' show ReceiptStatus;

/// A receipt that still needs the owner or the AI. Its photo is not here.
typedef OpenReceipt = ({
  String id,
  DateTime takenAt,
  ReceiptStatus status,

  /// In FCFA, when the owner has already entered the expense.
  int? typed,
});

typedef ReceiptDetail = ({
  Uint8List image,
  ReceiptStatus status,

  /// The expense it belongs to, if there is one already.
  String? entryId,

  /// What the AI answered, once it is ready. Checked again when it is shown.
  String? answer,
});

/// Receipts and their photos. A photo is read one at a time: never in a list.
class ReceiptRepository {
  ReceiptRepository(this._db);
  final AppDatabase _db;

  /// Google refused or failed this many times: only the owner tries again.
  static const mostAttempts = 3;

  /// Keeps the photo at once, before anything is read. Returns its ID.
  Future<String> add(Uint8List photo) async {
    final id = newId();
    await _db
        .into(_db.receipts)
        .insert(
          ReceiptsCompanion.insert(
            id: Value(id),
            status: ReceiptStatus.queued,
            image: Value(photo),
          ),
        );
    return id;
  }

  /// Null when it is gone.
  Future<ReceiptDetail?> load(String id) async {
    final r = await (_db.select(
      _db.receipts,
    )..where((r) => r.id.equals(id) & r.deletedAt.isNull())).getSingleOrNull();
    return r == null
        ? null
        : (
            image: r.image!,
            status: r.status,
            entryId: r.entryId,
            answer: r.draftJson,
          );
  }

  /// Newest first. Those of a deleted expense are left out, and come back if
  /// the deletion is undone.
  Stream<List<OpenReceipt>> watchOpen() {
    final receipts = _db.receipts, entries = _db.entries;
    return (_open([
      receipts.id,
      receipts.createdAt,
      receipts.status,
      entries.amount,
    ])..orderBy([OrderingTerm.desc(receipts.createdAt)])).watch().map(
      (rows) => [
        for (final r in rows)
          (
            id: r.read(receipts.id)!,
            takenAt: r.read(receipts.createdAt)!,
            status: r.readWithConverter<ReceiptStatus, String>(
              receipts.status,
            )!,
            typed: r.read(entries.amount),
          ),
      ],
    );
  }

  /// The next one to read, except those already [tried].
  Future<String?> nextQueued(Set<String> tried) async {
    final receipts = _db.receipts;
    final row =
        await (_open([receipts.id])
              ..where(
                receipts.status.equalsValue(ReceiptStatus.queued) &
                    receipts.id.isNotIn(tried),
              )
              ..orderBy([
                OrderingTerm.asc(receipts.attempts),
                OrderingTerm.desc(receipts.createdAt),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row?.read(receipts.id);
  }

  JoinedSelectStatement<HasResultSet, dynamic> _open(
    List<Expression<Object>> columns,
  ) {
    final receipts = _db.receipts, entries = _db.entries;
    return _db.selectOnly(receipts).join([
        leftOuterJoin(entries, entries.id.equalsExp(receipts.entryId)),
      ])
      ..addColumns(columns)
      ..where(
        receipts.deletedAt.isNull() &
            receipts.status.equalsValue(ReceiptStatus.applied).not() &
            entries.deletedAt.isNull(),
      );
  }

  // An answer can come late: it never changes a receipt that is finished,
  // erased or already read.
  Future<int> _whileQueued(String id, ReceiptsCompanion values) =>
      (_db.update(_db.receipts)..where(
            (r) =>
                r.id.equals(id) &
                r.deletedAt.isNull() &
                r.status.equalsValue(ReceiptStatus.queued),
          ))
          .write(values.copyWith(updatedAt: Value(DateTime.now().toUtc())));

  Future<void> setReady(String id, String answer) => _whileQueued(
    id,
    ReceiptsCompanion(
      status: const Value(ReceiptStatus.ready),
      draftJson: Value(answer),
    ),
  );

  /// Counts one failed attempt. The last one, or an [unreadable] receipt, stops
  /// the attempts until the owner asks again.
  Future<void> addFailure(String id, {required bool unreadable}) =>
      _db.transaction(() async {
        final r =
            await (_db.selectOnly(_db.receipts)
                  ..addColumns([_db.receipts.attempts])
                  ..where(_db.receipts.id.equals(id)))
                .getSingle();
        final attempts = r.read(_db.receipts.attempts)! + 1;
        await _whileQueued(
          id,
          ReceiptsCompanion(
            attempts: Value(attempts),
            status: Value(
              unreadable || attempts >= mostAttempts
                  ? ReceiptStatus.failed
                  : ReceiptStatus.queued,
            ),
          ),
        );
      });

  /// Puts [id], or every receipt that failed, back in the queue.
  Future<void> retry([String? id]) =>
      (_db.update(_db.receipts)..where(
            (r) =>
                r.deletedAt.isNull() &
                (id == null
                    ? r.status.equalsValue(ReceiptStatus.failed)
                    : r.id.equals(id) &
                          r.status.equalsValue(ReceiptStatus.applied).not()),
          ))
          .write(
            ReceiptsCompanion(
              status: const Value(ReceiptStatus.queued),
              attempts: const Value(0),
              draftJson: const Value(null),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );

  /// The expense stays as the owner entered it.
  Future<void> finish(String id) =>
      (_db.update(_db.receipts)..where(
            (r) =>
                r.id.equals(id) & r.deletedAt.isNull() & r.entryId.isNotNull(),
          ))
          .write(
            ReceiptsCompanion(
              status: const Value(ReceiptStatus.applied),
              draftJson: const Value(null),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );

  Future<Uint8List?> photoOf(String entryId) async {
    final receipts = _db.receipts;
    final row =
        await (_db.selectOnly(receipts)
              ..addColumns([receipts.image])
              ..where(receipts.entryId.equals(entryId)))
            .getSingleOrNull();
    return row?.read(receipts.image);
  }

  /// For good: only the empty record stays.
  Future<void> erase(String id) => _erase((r) => r.id.equals(id));

  Future<void> eraseOf(String entryId) =>
      _erase((r) => r.entryId.equals(entryId));

  /// The photos of deleted entries. Runs at each unlock, once the deletion can
  /// no longer be undone.
  Future<void> eraseForgotten() {
    final deleted = _db.selectOnly(_db.entries)
      ..addColumns([_db.entries.id])
      ..where(_db.entries.deletedAt.isNotNull());
    return _erase((r) => r.entryId.isInQuery(deleted));
  }

  Future<void> _erase(Expression<bool> Function(Receipts) which) {
    final now = DateTime.now().toUtc();
    return (_db.update(_db.receipts)..where(which)).write(
      ReceiptsCompanion(
        image: const Value(null),
        draftJson: const Value(null),
        entryId: const Value(null),
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }
}
