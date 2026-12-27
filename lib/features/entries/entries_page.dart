import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../plan/plan_page.dart';

/// The entries of [period] by day, newest first, in one category or in all.
class EntriesPage extends ConsumerStatefulWidget {
  const EntriesPage({super.key, required this.period, this.categoryId});
  final Period period;
  final String? categoryId;

  @override
  ConsumerState<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends ConsumerState<EntriesPage> {
  static const _page = 200;

  late String? _categoryId = widget.categoryId;
  int _limit = _page;
  String? _openId;

  /// Kept on screen while the next page is read.
  List<EntryLine> _lines = const [];

  Future<void> _delete(EntryLine line) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(entryRepositoryProvider);
    // Nothing to tell: a budget is only noted again as reached, or not.
    final budgets = ref.read(budgetRepositoryProvider);
    void say(String text, [SnackBarAction? action]) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: action,
          persist: false,
          duration: Duration(seconds: action == null ? 4 : 8),
        ),
      );
    try {
      await repository.delete(line.id);
    } catch (_) {
      say(t.saveProblem);
      return;
    }
    say(
      t.entryDeleted,
      SnackBarAction(
        label: t.cancel,
        onPressed: () async {
          try {
            await repository.restore(line.id);
          } catch (_) {
            say(t.cannotUndo);
            return;
          }
          await budgetNews(budgets, t);
        },
      ),
    );
    await budgetNews(budgets, t);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final query = (
      period: widget.period,
      categoryId: _categoryId,
      limit: _limit,
    );
    final lines = ref.watch(linesProvider(query));
    if (lines.value case final value?) _lines = value;
    final totals =
        ref.watch(categoryTotalsProvider(widget.period)).value ?? const [];
    final chosen = totals.where((c) => c.id == _categoryId).firstOrNull;
    final spent = [
      for (final c in totals)
        if (c.kind == CategoryKind.expense) c.amount,
    ].fold(0, (a, b) => a + b);

    // Day titles and entries, one after the other.
    final rows = <Object>[];
    for (final line in _lines) {
      final previous = rows.lastOrNull;
      if (previous is! EntryLine || previous.occurredOn != line.occurredOn) {
        rows.add(line.occurredOn.iso);
      }
      rows.add(line);
    }

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              sliver: SliverList.list(
                children: [
                  PageHeader(t.entries, back: true),
                  const SizedBox(height: 14),
                  Semantics(
                    container: true,
                    label: t.filterByCategory,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in [
                          (id: null, name: t.all),
                          for (final c in totals) (id: c.id, name: c.name),
                        ])
                          Choice.chip(
                            label: c.name,
                            selected: c.id == _categoryId,
                            onTap: () => setState(() {
                              _categoryId = c.id;
                              _limit = _page;
                              _openId = null;
                              _lines = const [];
                            }),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    formatPeriod(widget.period, t.localeName),
                    style: text.bodySmall,
                  ),
                  Text(
                    chosen?.kind == CategoryKind.income
                        ? t.receivedIn(formatFcfa(chosen!.amount, t.localeName))
                        : t.spentIn(
                            formatFcfa(
                              _categoryId == null ? spent : chosen?.amount ?? 0,
                              t.localeName,
                            ),
                          ),
                    style: text.titleSmall,
                  ),
                  if (lines.hasError)
                    LoadFailed(
                      onRetry: () => ref.invalidate(linesProvider(query)),
                    )
                  else if (lines.hasValue && _lines.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(t.noEntries),
                    ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  if (i == rows.length - 1 && _lines.length >= _limit) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _lines.length >= _limit) {
                        setState(() => _limit += _page);
                      }
                    });
                  }
                  return switch (rows[i]) {
                    final EntryLine line => _Line(
                      line,
                      open: line.id == _openId,
                      onTap: () => setState(
                        () => _openId = line.id == _openId ? null : line.id,
                      ),
                      onDelete: () => _delete(line),
                    ),
                    final iso => Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 2),
                      child: Semantics(
                        header: true,
                        child: Text(
                          formatDay(Day.parse(iso as String), t.localeName),
                          style: text.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(
    this.line, {
    required this.open,
    required this.onTap,
    required this.onDelete,
  });
  final EntryLine line;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final fee = line.feeOfId != null;
    final categories = line.categories ?? '';
    final what = switch (line.kind) {
      EntryKind.transfer => t.transfer,
      EntryKind.revaluation => t.valueUpdate,
      _ => fee ? t.transferFee : categories,
    };
    final title = line.merchant ?? line.note ?? what;
    final details = switch (line.kind) {
      EntryKind.transfer => t.fromTo(line.account, line.toAccount!),
      EntryKind.revaluation => line.account,
      _ => title == categories ? line.account : '$categories, ${line.account}',
    };
    final amount = switch (line.kind) {
      EntryKind.expense => formatSigned(-line.amount, t.localeName),
      EntryKind.transfer => formatNumber(line.amount, t.localeName),
      _ => formatSigned(line.amount, t.localeName),
    };
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: text.labelLarge?.copyWith(fontSize: 16),
                            ),
                            Text(details, style: text.bodySmall),
                            if (line.merchant != null && line.note != null)
                              Text(line.note!, style: text.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(amount, style: text.titleSmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  if (line.kind != EntryKind.revaluation)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.push(
                          '/entry?id=${line.feeOfId ?? line.id}',
                        ),
                        child: Text(
                          fee ? t.editTransfer : t.edit,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  if (line.kind != EntryKind.revaluation && !fee)
                    const SizedBox(width: 8),
                  if (!fee)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onDelete,
                        child: Text(t.delete, textAlign: TextAlign.center),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
