import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/budget_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../l10n/app_localizations.dart';
import 'goals.dart';
import 'recurring.dart';

/// What to tell the owner about budgets that have just reached 80% or 100%.
/// Null: nothing. A failure is silent: it must never look like a failed save.
/// It reads figures: never call it while locked.
Future<String?> budgetNews(BudgetRepository budgets, AppLocalizations t) async {
  try {
    final reached = await budgets.newlyReached();
    if (reached.isEmpty) return null;
    return [
      for (final b in reached)
        '${t.budgetReached(b.name, b.percent)} ${_left(b, t)}',
    ].join('\n');
  } catch (_) {
    return null;
  }
}

String _left(BudgetStatus b, AppLocalizations t) => switch (b.left) {
  0 => t.budgetUsedUp,
  < 0 => t.budgetOver(formatNumber(-b.left, t.localeName)),
  _ => t.budgetLeft(formatNumber(b.left, t.localeName)),
};

/// What waits for an answer, what comes next, the budgets of the month and the
/// savings goals.
class PlanPage extends ConsumerWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final budgets = ref.watch(budgetsProvider);
    final pending = ref.watch(pendingProvider);
    final rules = ref.watch(rulesProvider);
    final goals = ref.watch(goalsProvider);
    final today = ref.watch(todayProvider);
    final all = budgets.value ?? const <BudgetStatus>[];
    // The closest to its limit first.
    final set = all.where((b) => b.limit > 0).toList()
      ..sort((a, b) => (b.spent * a.limit).compareTo(a.spent * b.limit));
    final others = all.where((b) => b.limit == 0);
    Widget title(String title) =>
        Semantics(header: true, child: Text(title, style: text.titleMedium));
    Widget add(String label, String path) => Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => context.push(path),
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        icon: const Icon(Icons.add),
        label: Text(label),
      ),
    );
    void open(BudgetStatus b) => showSheet<void>(context, (_) => _Sheet(b));

    return TabPage(
      title: t.navPlan,
      children: [
        if (budgets.hasError ||
            pending.hasError ||
            rules.hasError ||
            goals.hasError)
          LoadFailed(
            onRetry: () => ref
              ..invalidate(budgetsProvider)
              ..invalidate(pendingProvider)
              ..invalidate(rulesProvider)
              ..invalidate(goalsProvider),
          )
        else if (budgets.hasValue &&
            pending.hasValue &&
            rules.hasValue &&
            goals.hasValue) ...[
          for (final p in pending.requireValue)
            PendingCard(p, key: ValueKey(p.id)),
          title(t.upcoming),
          if (rules.requireValue.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(t.noRecurring),
            ),
          for (final r in rules.requireValue) UpcomingRow(r),
          add(t.addRecurring, '/recurring'),
          const SizedBox(height: 16),
          title(t.budgetsOf(formatMonth(today, t.localeName))),
          if (set.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(t.noBudgets),
            ),
          for (final b in set) _Budget(b, onTap: () => open(b)),
          const SizedBox(height: 16),
          title(t.goals),
          if (goals.requireValue.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(t.noGoals),
            )
          else
            GoalCards(goals.requireValue),
          add(t.addGoal, '/goal'),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 24),
            title(t.withoutBudget),
            for (final b in others) RowLink(b.name, onTap: () => open(b)),
          ],
        ],
      ],
    );
  }
}

class _Budget extends StatelessWidget {
  const _Budget(this.budget, {required this.onTap});
  final BudgetStatus budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final b = budget;
    final near = b.level > 0;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The figures go under the name when both do not fit on a line.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(b.name, style: text.titleSmall),
                  Text.rich(
                    TextSpan(
                      text: formatNumber(b.spent, t.localeName),
                      children: [
                        TextSpan(
                          text:
                              '\u00a0/\u00a0${formatNumber(b.limit, t.localeName)}',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ProgressBar(b.spent, of: b.limit, highlight: near),
              const SizedBox(height: 6),
              Text(
                b.level == 80 ? '${t.budgetSoon} ${_left(b, t)}' : _left(b, t),
                style: near
                    ? text.labelLarge?.copyWith(
                        color: b.left < 0 ? AppColors.danger : null,
                      )
                    : text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.budget);
  final BudgetStatus budget;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  late final _repository = ref.read(budgetRepositoryProvider);
  late final _average = _repository.average(widget.budget.id);
  late final _limit = TextEditingController(
    text: widget.budget.limit == 0 ? '' : formatTyped(widget.budget.limit),
  );
  String? _error;

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save(int? limit) async {
    final t = AppLocalizations.of(context);
    if (limit == null) {
      setState(() => _error = t.invalidBudget);
      return;
    }
    try {
      await _repository.set(widget.budget.id, limit);
    } catch (_) {
      if (mounted) setState(() => _error = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final exists = widget.budget.limit > 0;
    return SheetBody(
      title: widget.budget.name,
      actions: [
        FilledButton(
          onPressed: () => _save(parseAmount(_limit.text, Currency.xof)),
          child: Text(t.save),
        ),
        if (exists)
          OutlinedButton(
            onPressed: () => _save(0),
            child: Text(t.removeBudget),
          ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(
          t.monthlyBudget,
          child: AmountField(_limit, autofocus: !exists, error: _error),
        ),
        FutureBuilder(
          future: _average,
          builder: (_, average) => switch (average.data) {
            (:final amount, :final months)? => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                t.averageSpent(formatFcfa(amount, t.localeName), months),
              ),
            ),
            null => const SizedBox.shrink(),
          },
        ),
        Text(t.budgetFrom, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
