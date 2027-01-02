import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../generated/schema.dart';

/// Data of version 1 with every kind of row, all invented.
const _version1 = '''
INSERT INTO categories (id, created_at, updated_at, name, kind)
  VALUES ('food', '2026-12-01T00:00:00.000Z', '2026-12-01T00:00:00.000Z', 'Food', 'expense');
INSERT INTO accounts (id, created_at, updated_at, name, kind, opening_balance, opened_on)
  VALUES ('cash', '2026-12-01T00:00:00.000Z', '2026-12-01T00:00:00.000Z', 'Cash', 'cash', 500, '2026-12-01');
INSERT INTO entries (id, created_at, updated_at, kind, account_id, amount, occurred_on, note, source)
  VALUES ('e', '2026-12-02T00:00:00.000Z', '2026-12-02T00:00:00.000Z', 'expense', 'cash', 70, '2026-12-02', 'été', 'manual');
INSERT INTO entry_splits (id, created_at, updated_at, entry_id, category_id, amount)
  VALUES ('s', '2026-12-02T00:00:00.000Z', '2026-12-02T00:00:00.000Z', 'e', 'food', 70);
INSERT INTO settings (key, value) VALUES ('last_account', 'cash');
''';

void main() {
  final verifier = SchemaVerifier(GeneratedHelper());

  test('version 1 becomes the current version and keeps every row', () async {
    final old = await verifier.schemaAt(1);
    old.rawDatabase.execute(_version1);
    Map<String, String> rows() => {
      for (final t in [
        'accounts',
        'categories',
        'entries',
        'entry_splits',
        'settings',
      ])
        t: old.rawDatabase.select('SELECT * FROM $t').toString(),
    };
    final before = rows();
    expect(before.values, everyElement(isNot('[]')));

    final db = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    expect(rows(), before);
    await db.close();
  });

  test('version 2 keeps its budgets', () async {
    final old = await verifier.schemaAt(2);
    old.rawDatabase.execute('''
$_version1
INSERT INTO budgets (id, created_at, updated_at, category_id, from_month, monthly_limit)
  VALUES ('b', '2026-12-02T00:00:00.000Z', '2026-12-02T00:00:00.000Z', 'food', '2026-12-01', 900);
''');
    String rows() => [
      for (final t in ['entries', 'entry_splits'])
        old.rawDatabase.select('SELECT * FROM $t'),
      old.rawDatabase.select(
        'SELECT id, category_id, from_month, monthly_limit FROM budgets',
      ),
    ].toString();
    final before = rows();
    final db = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    expect(rows(), before);
    final budget = await db.select(db.budgets).getSingle();
    expect((budget.period, budget.spentBefore), (PeriodKind.month, 0));
    await db.close();
  });

  test('version 5 stopped after the first new column runs again', () async {
    final old = await verifier.schemaAt(5);
    old.rawDatabase.execute(
      "ALTER TABLE budgets ADD COLUMN period TEXT NOT NULL DEFAULT 'month'",
    );
    final db = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    await db.close();
  });

  test('version 3 keeps its recurring entries', () async {
    final old = await verifier.schemaAt(3);
    old.rawDatabase.execute('''
$_version1
INSERT INTO recurring_rules (id, created_at, updated_at, kind, label, account_id, category_id, amount, frequency, starts_on)
  VALUES ('r', '2026-12-02T00:00:00.000Z', '2026-12-02T00:00:00.000Z', 'expense', 'Loyer', 'cash', 'food', 90, 'monthly', '2026-12-31');
INSERT INTO occurrences (id, created_at, updated_at, rule_id, due_on, status, entry_id)
  VALUES ('o', '2026-12-31T00:00:00.000Z', '2026-12-31T00:00:00.000Z', 'r', '2026-12-31', 'confirmed', 'e');
''');
    String rows() => [
      for (final t in ['entries', 'recurring_rules', 'occurrences'])
        old.rawDatabase.select('SELECT * FROM $t'),
    ].toString();
    final before = rows();
    final db = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    expect(rows(), before);
    expect(await db.select(db.recurringRules).get(), hasLength(1));
    await db.close();
  });

  test('version 4 keeps its goals', () async {
    final old = await verifier.schemaAt(4);
    old.rawDatabase.execute('''
$_version1
INSERT INTO savings_goals (id, created_at, updated_at, name, target_amount, target_date)
  VALUES ('g', '2026-12-02T00:00:00.000Z', '2026-12-02T00:00:00.000Z', 'Vélo', 9000, '2027-06-01');
INSERT INTO goal_movements (id, created_at, updated_at, goal_id, amount, moved_on)
  VALUES ('m', '2026-12-03T00:00:00.000Z', '2026-12-03T00:00:00.000Z', 'g', 400, '2026-12-03');
''');
    String rows() => [
      for (final t in ['entries', 'savings_goals', 'goal_movements'])
        old.rawDatabase.select('SELECT * FROM $t'),
    ].toString();
    final before = rows();
    final db = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    expect(rows(), before);
    expect(await db.select(db.goalMovements).get(), hasLength(1));
    await db.close();
  });

  test('an upgrade stopped before its end runs again', () async {
    final old = await verifier.schemaAt(1);
    final first = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(first, AppDatabase.currentVersion);
    await first.close();
    // The table is there, but the version was not written.
    old.rawDatabase.userVersion = 1;
    final again = AppDatabase(old.newConnection());
    await verifier.migrateAndValidate(again, AppDatabase.currentVersion);
    await again.close();
  });

  test('a new database is the current version', () async {
    final db = AppDatabase(NativeDatabase.memory());
    await verifier.migrateAndValidate(db, AppDatabase.currentVersion);
    await db.close();
  });
}
