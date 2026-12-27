import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/database.dart';

export '../db/database.dart' show CategoryKind, BuiltInCategory;

class CategoryInfo {
  const CategoryInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.archived,
  });
  final String id;
  final String name;
  final CategoryKind kind;
  final bool archived;

  /// Quick add and transfers save into these.
  bool get required => const {
    BuiltInCategory.toSortExpense,
    BuiltInCategory.toSortIncome,
    BuiltInCategory.fees,
  }.contains(id);
}

class CategoryRepository {
  CategoryRepository(this._db, {this._clock = DateTime.now});
  final AppDatabase _db;
  final DateTime Function() _clock;

  Stream<List<CategoryInfo>> watchAll() =>
      (_db.select(_db.categories)
            ..where((c) => c.deletedAt.isNull())
            ..orderBy([
              (c) => OrderingTerm.asc(c.archived),
              (_) => OrderingTerm.asc(
                CustomExpression<int>(
                  categoryPlace('categories.id'),
                  watchedTables: [_db.settings],
                ),
                nulls: NullsOrder.last,
              ),
              (c) => OrderingTerm.asc(c.createdAt),
              (c) => OrderingTerm.asc(c.rowId),
            ]))
          .watch()
          .map(
            (rows) => [
              for (final c in rows)
                CategoryInfo(
                  id: c.id,
                  name: c.name,
                  kind: c.kind,
                  archived: c.archived,
                ),
            ],
          );

  /// The form checks the name first. Throws [ArgumentError] if it did not.
  Future<void> add(String name, CategoryKind kind) => _db
      .into(_db.categories)
      .insert(
        CategoriesCompanion.insert(
          name: _clean(name),
          kind: kind,
          createdAt: Value(_clock().toUtc()),
        ),
      );

  Future<void> rename(String id, String name) => _write(
    id,
    CategoriesCompanion(
      name: Value(_clean(name)),
      updatedAt: Value(_clock().toUtc()),
    ),
  );

  /// Puts [ids] first, in this order, on every screen that lists categories by
  /// name. The others keep their order, after them.
  Future<void> reorder(List<String> ids) => _db.transaction(() async {
    final all = [for (final c in await watchAll().first) c.id];
    final order = {...ids.where(all.contains), ...all};
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: categoryOrderKey,
            value: jsonEncode([...order]),
          ),
        );
  });

  /// An archived category leaves the forms. Past figures keep it.
  Future<void> setArchived(CategoryInfo category, bool archived) {
    if (category.required) {
      throw ArgumentError('${category.id} is always needed');
    }
    return _write(
      category.id,
      CategoriesCompanion(
        archived: Value(archived),
        updatedAt: Value(_clock().toUtc()),
      ),
    );
  }

  static String _clean(String name) {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60) throw ArgumentError('name');
    return clean;
  }

  Future<void> _write(String id, CategoriesCompanion values) =>
      (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(values);
}
