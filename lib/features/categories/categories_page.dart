import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/category_repository.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  CategoryKind _kind = CategoryKind.expense;

  void _open([CategoryInfo? category]) => showSheet<void>(
    context,
    (_) => _CategorySheet(kind: _kind, category: category),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final categories = ref.watch(categoriesProvider);
    final shown = [...?categories.value?.where((c) => c.kind == _kind)];
    final archived = shown.where((c) => c.archived);
    return SubPage(
      title: t.categories,
      bottom: FilledButton(onPressed: _open, child: Text(t.newCategory)),
      children: [
        Segments(
          label: t.categories,
          items: [
            (id: CategoryKind.expense.name, name: t.expenseCategories),
            (id: CategoryKind.income.name, name: t.incomeCategories),
          ],
          selected: _kind.name,
          onPick: (k) => setState(() => _kind = CategoryKind.values.byName(k)),
        ),
        const SizedBox(height: 8),
        if (categories.hasError)
          LoadFailed(onRetry: () => ref.invalidate(categoriesProvider)),
        for (final c in shown.where((c) => !c.archived))
          RowLink(c.name, onTap: () => _open(c)),
        if (archived.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            t.archivedSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final c in archived)
            RowLink(c.name, muted: true, onTap: () => _open(c)),
        ],
      ],
    );
  }
}

class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({required this.kind, this.category});
  final CategoryKind kind;
  final CategoryInfo? category;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  late final _name = TextEditingController(text: widget.category?.name);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(CategoryRepository r) change) async {
    final t = AppLocalizations.of(context);
    try {
      await change(ref.read(categoryRepositoryProvider));
    } catch (_) {
      if (mounted) setState(() => _error = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty || name.length > 60) {
      setState(() => _error = AppLocalizations.of(context).invalidName);
      return;
    }
    final category = widget.category;
    _run(
      (r) => category == null
          ? r.add(name, widget.kind)
          : r.rename(category.id, name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final category = widget.category;
    return SheetBody(
      title: category == null ? t.newCategory : t.editCategory,
      actions: [
        FilledButton(onPressed: _save, child: Text(t.save)),
        if (category != null && !category.required)
          OutlinedButton(
            onPressed: () =>
                _run((r) => r.setArchived(category, !category.archived)),
            child: Text(category.archived ? t.unarchive : t.archive),
          ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(
          t.name,
          child: TextField(
            controller: _name,
            autofocus: category == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(errorText: _error),
          ),
        ),
        if (category?.required ?? false)
          Text(
            t.categoryRequired,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
