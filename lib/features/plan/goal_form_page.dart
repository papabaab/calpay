import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/goal_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import 'goals.dart';
import 'recurring.dart' show sayWithUndo;

/// Adds a savings goal, or changes the one called [id].
class GoalFormPage extends ConsumerStatefulWidget {
  const GoalFormPage({super.key, this.id});
  final String? id;

  @override
  ConsumerState<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends ConsumerState<GoalFormPage> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  Day? _date; // null: in a year
  Goal? _old; // the goal being changed
  String? _problem;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final Goal g;
    try {
      final goals = await ref.read(goalsProvider.future);
      g = goals.firstWhere((g) => g.id == widget.id);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = AppLocalizations.of(context).goalGone);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _old = g;
      _name.text = g.name;
      _target.text = formatTyped(g.target);
      _date = g.date;
    });
  }

  /// Leaves the page, or explains what failed.
  Future<void> _run(
    Future<void> Function(GoalRepository r) change, {
    required void Function(ScaffoldMessengerState m, AppLocalizations t) say,
  }) async {
    if (_saving) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await change(ref.read(goalRepositoryProvider));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = t.saveProblem;
      });
      return;
    }
    if (!mounted) return;
    say(messenger, t);
    Navigator.pop(context);
  }

  void _delete() {
    final id = widget.id!;
    final repository = ref.read(goalRepositoryProvider);
    _run(
      (r) => r.delete(id),
      say: (m, t) =>
          sayWithUndo(m, t, t.goalDeleted, () => repository.restore(id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final editing = widget.id != null;
    final title = editing ? t.editGoal : t.newGoal;
    if (editing && _old == null) {
      return SubPage(
        title: title,
        children: [if (_problem case final p?) ProblemText(p)],
      );
    }
    final date = _date ?? Day(today.year + 1, today.month, today.day);
    final target = parseAmount(_target.text, Currency.xof);
    final name = _name.text.trim();
    return SubPage(
      title: title,
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_problem case final p?) ProblemText(p),
          FilledButton(
            onPressed: target == null || name.isEmpty || _saving
                ? null
                : () => _run(
                    (r) => r.save(
                      id: widget.id,
                      name: name,
                      target: target,
                      date: date,
                    ),
                    say: (m, t) => m
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(t.goalStored))),
                  ),
            child: Text(t.save),
          ),
        ],
      ),
      children: [
        Labeled(
          t.name,
          child: TextField(
            controller: _name,
            autofocus: !editing,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(hintText: t.goalExample),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Labeled(
          t.goalAmount,
          child: AmountField(
            _target,
            key: const Key('amount'),
            onChanged: () => setState(() {}),
            style: text.headlineMedium,
          ),
        ),
        Labeled(
          t.goalDate,
          child: DayField(
            day: date,
            today: today,
            // The date of an old goal can be over.
            first: date.isBefore(today) ? date : today,
            last: Day(today.year + 50, 12, 31),
            onPick: (d) => setState(() => _date = d),
          ),
        ),
        if (target != null)
          Text(
            goalAdvice(
              Goal(
                id: '',
                name: name,
                target: target,
                date: date,
                saved: _old?.saved ?? 0,
              ),
              today,
              t,
            ),
            style: text.titleSmall,
          ),
        if (editing) ...[
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: _saving ? null : _delete,
            child: Text(t.deleteGoal),
          ),
          const SizedBox(height: 6),
          Text(t.deleteGoalHelp, style: text.bodySmall),
        ],
      ],
    );
  }
}
