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
import '../../core/money/period.dart';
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

/// What waits for an answer, what comes next, the budgets under way and the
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
          title(t.budgets),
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
              Text(
                [
                  formatPeriod(b.period, t.localeName),
                  if (b.before > 0)
                    t.budgetWithBefore(formatNumber(b.before, t.localeName)),
                ].join(' \u00b7 '),
                style: text.bodySmall,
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
  // A removed budget keeps its period: a new one starts again by month.
  late PeriodKind _kind = widget.budget.limit == 0
      ? PeriodKind.month
      : widget.budget.period.kind;
  late Future<({int amount, int count})?> _average = _readAverage();
  late final _limit = TextEditingController(
    text: widget.budget.limit == 0 ? '' : formatTyped(widget.budget.limit),
  );
  late final _before = TextEditingController(
    text: widget.budget.before == 0 ? '' : formatTyped(widget.budget.before),
  );

  /// The day picked to fill [_before]. Null: typed by hand, or nothing.
  Day? _since;
  String? _limitError;
  String? _beforeError;
  String? _problem;

  Future<({int amount, int count})?> _readAverage() =>
      _repository.average(widget.budget.id, _kind);

  Period get _period => Period.containing(_kind, ref.read(todayProvider));

  @override
  void dispose() {
    _limit.dispose();
    _before.dispose();
    super.dispose();
  }

  void _pickKind(String name) {
    final kind = PeriodKind.values.byName(name);
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _average = _readAverage();
      _beforeError = null;
      // What came before one period can be inside the other: counted twice.
      _before.clear();
    });
    final since = _since;
    if (since != null) _fill(since);
  }

  Future<void> _pickSince() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final last = _period.first.plusDays(-1);
    final since = await pickDay(context, shown: _since ?? last, last: last);
    if (since != null && mounted) await _fill(since);
  }

  /// Takes what was spent from [since] until the period.
  Future<void> _fill(Day since) async {
    final kind = _kind;
    if (!since.isBefore(_period.first)) return setState(() => _since = null);
    setState(() => _since = since);
    try {
      final spent = await _repository.spentBefore(
        widget.budget.id,
        kind,
        since,
      );
      // Changed meanwhile: another answer is on its way, or none is wanted.
      if (!mounted || kind != _kind || since != _since) return;
      setState(() {
        _beforeError = null;
        _before.text = formatTyped(spent);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _since = null;
        _beforeError = AppLocalizations.of(context).loadFailed;
      });
    }
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final limit = parseAmount(_limit.text, Currency.xof);
    final before = _before.text.trim().isEmpty ? 0 : parseBalance(_before.text);
    setState(() {
      _limitError = limit == null ? t.invalidBudget : null;
      _beforeError = before == null || before < 0 ? t.invalidBudget : null;
    });
    if (limit == null || _beforeError != null) return;
    await _set(limit, before!);
  }

  Future<void> _set(int limit, [int before = 0]) async {
    try {
      await _repository.set(
        widget.budget.id,
        limit,
        period: _kind,
        before: before,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _problem = AppLocalizations.of(context).saveProblem);
      }
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final exists = widget.budget.limit > 0;
    final period = formatPeriod(_period, t.localeName);
    return SheetBody(
      title: widget.budget.name,
      actions: [
        FilledButton(onPressed: _save, child: Text(t.save)),
        if (exists)
          OutlinedButton(onPressed: () => _set(0), child: Text(t.removeBudget)),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(
          t.period,
          child: Picker(
            items: [
              (id: PeriodKind.week.name, name: t.week),
              (id: PeriodKind.month.name, name: t.month),
              (id: PeriodKind.quarter.name, name: t.quarter),
              (id: PeriodKind.halfYear.name, name: t.halfYear),
              (id: PeriodKind.year.name, name: t.year),
            ],
            selected: _kind.name,
            onPick: _pickKind,
          ),
        ),
        Labeled(
          t.budgetAmount(period),
          child: AmountField(_limit, autofocus: !exists, error: _limitError),
        ),
        FutureBuilder(
          future: _average,
          builder: (_, average) => switch (average.data) {
            (:final amount, :final count)? => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                t.averageSpent(
                  _kind.name,
                  formatFcfa(amount, t.localeName),
                  count,
                ),
              ),
            ),
            null => const SizedBox.shrink(),
          },
        ),
        Labeled(
          t.spentBefore,
          child: AmountField(
            _before,
            error: _beforeError,
            onChanged: () => setState(() => _since = null),
          ),
        ),
        if (_since case final since?)
          Text(
            t.spentSince(
              formatShortDay(since, t.localeName),
              formatShortDay(_period.first.plusDays(-1), t.localeName),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _pickSince,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.calendar_today_rounded, size: 20),
            label: Text(t.takeSince),
          ),
        ),
        Text(t.spentBeforeHelp(period), style: small),
        const SizedBox(height: 10),
        Text(t.budgetFrom, style: small),
        if (_problem case final p?) ...[
          const SizedBox(height: 10),
          ProblemText(p),
        ],
      ],
    );
  }
}
