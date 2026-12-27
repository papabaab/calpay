import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/goal_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import 'recurring.dart' show sayWithUndo;

/// What remains to be done for a goal, in a few words.
String goalAdvice(Goal g, Day today, AppLocalizations t) {
  final amount = formatNumber(g.monthly(today), t.localeName);
  if (g.left == 0) return t.goalReached;
  if (today.isAfter(g.date)) return t.goalLate(amount);
  if (today.year == g.date.year && today.month == g.date.month) {
    return t.goalLastMonth(amount);
  }
  return t.goalMonthly(amount, formatMonthInside(g.date, t.localeName));
}

/// Two on a line, as in the mockup, or one with large text.
class GoalCards extends StatelessWidget {
  const GoalCards(this.goals, {super.key});
  final List<Goal> goals;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < goals.length; i += 2)
        Pair(
          _Card(goals[i]),
          i + 1 < goals.length ? _Card(goals[i + 1]) : const SizedBox.shrink(),
        ),
    ],
  );
}

class _Card extends ConsumerWidget {
  const _Card(this.goal);
  final Goal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final g = goal;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: MergeSemantics(
        child: Material(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showSheet<void>(context, (_) => _MoneySheet(g)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(g.name, style: text.titleSmall),
                  const SizedBox(height: 8),
                  ProgressBar(g.saved, of: g.target),
                  const SizedBox(height: 8),
                  Text(_progress(g, t)),
                  Text(
                    goalAdvice(g, ref.watch(todayProvider), t),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _progress(Goal g, AppLocalizations t) => t.goalProgress(
  formatNumber(g.saved, t.localeName),
  formatNumber(g.target, t.localeName),
);

/// Sets money aside for a goal, or takes it back.
class _MoneySheet extends ConsumerStatefulWidget {
  const _MoneySheet(this.goal);
  final Goal goal;

  @override
  ConsumerState<_MoneySheet> createState() => _MoneySheetState();
}

class _MoneySheetState extends ConsumerState<_MoneySheet> {
  final _amount = TextEditingController();
  String? _error;
  bool _busy = false; // a second touch would count the money twice

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _move({required bool back}) async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final g = widget.goal;
    final amount = parseAmount(_amount.text, Currency.xof);
    if (amount == null) {
      setState(() => _error = t.invalidBudget);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final goals = ref.read(goalRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    final String id;
    try {
      id = await goals.move(g.id, back ? -amount : amount);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is NotEnoughSetAside
            ? t.takeTooMuch(formatFcfa(g.saved, t.localeName))
            : t.saveProblem;
      });
      return;
    }
    if (!mounted) return;
    final shown = formatFcfa(amount, t.localeName);
    sayWithUndo(
      messenger,
      t,
      back ? t.goalTaken(g.name, shown) : t.goalMoved(g.name, shown),
      () => goals.undoMove(id),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final g = widget.goal;
    return SheetBody(
      title: g.name,
      actions: [
        FilledButton(
          onPressed: _busy ? null : () => _move(back: false),
          child: Text(t.setAsideAction),
        ),
        if (g.saved > 0)
          OutlinedButton(
            onPressed: _busy ? null : () => _move(back: true),
            child: Text(t.takeBack),
          ),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.push('/goal?id=${g.id}');
                },
          child: Text(t.editGoal),
        ),
      ],
      children: [
        Text(
          '${_progress(g, t)}\n${goalAdvice(g, ref.watch(todayProvider), t)}',
        ),
        const SizedBox(height: 14),
        Labeled(
          t.amountFcfa,
          child: AmountField(_amount, autofocus: true, error: _error),
        ),
        Text(t.setAsideHelp, style: text.bodySmall),
      ],
    );
  }
}
