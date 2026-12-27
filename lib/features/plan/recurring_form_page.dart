import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/category_repository.dart';
import '../../core/data/entry_repository.dart' show EntryKind, NamedItem;
import '../../core/data/providers.dart';
import '../../core/data/recurring_repository.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import 'recurring.dart';
import 'reminders.dart';

/// Adds a recurring expense or income, or changes the one called [id].
class RecurringFormPage extends ConsumerStatefulWidget {
  const RecurringFormPage({super.key, this.id});
  final String? id;

  @override
  ConsumerState<RecurringFormPage> createState() => _RecurringFormPageState();
}

class _RecurringFormPageState extends ConsumerState<RecurringFormPage> {
  EntryKind _kind = EntryKind.expense;
  final _label = TextEditingController();
  final _amount = TextEditingController();
  String? _accountId; // null: the last used one
  String? _categoryId; // null: "À classer"
  Frequency _frequency = Frequency.monthly;
  Day? _next; // null: today
  RuleDraft? _old; // the rule being changed
  String? _problem;
  bool _saving = false;
  late final _allowed = ref.read(remindersProvider).allowed();

  String get _toSort => _kind == EntryKind.income
      ? BuiltInCategory.toSortIncome
      : BuiltInCategory.toSortExpense;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load();
  }

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final RuleDraft d;
    try {
      final rules = await ref.read(rulesProvider.future);
      d = rules.firstWhere((r) => r.id == widget.id).draft;
    } catch (_) {
      if (mounted) {
        setState(() => _problem = AppLocalizations.of(context).ruleGone);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _old = d;
      _kind = d.kind;
      _label.text = d.label;
      _amount.text = formatTyped(d.amount);
      _accountId = d.accountId;
      _categoryId = d.categoryId;
      _frequency = d.frequency;
      _next = d.next;
    });
  }

  RuleDraft? _draft(String? accountId) {
    final amount = parseAmount(_amount.text, Currency.xof);
    if (amount == null || accountId == null || _label.text.trim().isEmpty) {
      return null;
    }
    return RuleDraft(
      kind: _kind,
      label: _label.text,
      accountId: accountId,
      categoryId: _categoryId,
      amount: amount,
      frequency: _frequency,
      next: _next ?? ref.read(todayProvider),
    );
  }

  /// Leaves the page, or explains what failed.
  Future<void> _run(
    Future<void> Function(RecurringRepository r) change, {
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
      await change(ref.read(recurringRepositoryProvider));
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
    final repository = ref.read(recurringRepositoryProvider);
    _run(
      (r) => r.delete(id),
      say: (m, t) =>
          sayWithUndo(m, t, t.ruleDeleted, () => repository.restore(id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final lastUsed = ref.watch(accountNamesProvider).value?.firstOrNull?.id;
    final editing = widget.id != null;

    // What is archived leaves the lists, except what this rule already uses.
    final accounts = <NamedItem>[
      for (final a
          in ref.watch(accountsProvider).value ?? const <AccountInfo>[])
        if (a.id == _old?.accountId ||
            !a.archived && a.kind != AccountKind.crypto)
          (id: a.id, name: a.name),
    ];
    final wanted = _kind == EntryKind.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final categories = <NamedItem>[
      for (final c
          in ref.watch(categoriesProvider).value ?? const <CategoryInfo>[])
        if (c.kind == wanted && (!c.archived || c.id == _categoryId))
          (id: c.id, name: c.name),
    ];
    final accountId = _accountId ?? lastUsed ?? accounts.firstOrNull?.id;
    final draft = _draft(accountId);
    final title = editing ? t.editRecurring : t.newRecurring;

    if (editing && _old == null) {
      return SubPage(
        title: title,
        children: [if (_problem case final p?) ProblemText(p)],
      );
    }
    return SubPage(
      title: title,
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_problem case final p?) ProblemText(p),
          FilledButton(
            onPressed: draft == null || _saving
                ? null
                : () => _run(
                    (r) => r.save(draft, id: widget.id),
                    say: (m, t) => m
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(t.ruleSaved))),
                  ),
            child: Text(t.save),
          ),
        ],
      ),
      children: [
        if (!editing) ...[
          Segments(
            label: t.newRecurring,
            items: [
              (id: EntryKind.expense.name, name: t.expense),
              (id: EntryKind.income.name, name: t.income),
            ],
            selected: _kind.name,
            onPick: (k) => setState(() {
              _kind = EntryKind.values.byName(k);
              _categoryId = null;
            }),
          ),
          const SizedBox(height: 15),
        ],
        Labeled(
          t.name,
          child: TextField(
            controller: _label,
            autofocus: !editing,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(hintText: t.recurringExample),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Labeled(
          t.amountFcfa,
          child: AmountField(
            _amount,
            key: const Key('amount'),
            onChanged: () => setState(() {}),
            style: text.headlineMedium,
          ),
        ),
        Pair(
          Labeled(
            t.account,
            child: Picker(
              items: accounts,
              selected: accountId,
              onPick: (id) => setState(() => _accountId = id),
            ),
          ),
          Labeled(
            t.category,
            child: Picker(
              items: categories,
              selected: _categoryId ?? _toSort,
              onPick: (id) => setState(() => _categoryId = id),
            ),
          ),
        ),
        // Not Labeled: a screen reader must find each choice on its own.
        ExcludeSemantics(child: Text(t.comesBack, style: text.labelLarge)),
        const SizedBox(height: 5),
        Segments(
          label: t.comesBack,
          items: [
            (id: Frequency.weekly.name, name: t.week),
            (id: Frequency.monthly.name, name: t.month),
            (id: Frequency.yearly.name, name: t.year),
          ],
          selected: _frequency.name,
          onPick: (f) =>
              setState(() => _frequency = Frequency.values.byName(f)),
        ),
        const SizedBox(height: 14),
        Labeled(
          t.nextDate,
          child: DayField(
            day: _next ?? today,
            today: today,
            first: today,
            last: Day(today.year + 5, today.month, today.day),
            onPick: (d) => setState(() => _next = d),
          ),
        ),
        Text(t.recurringHelp, style: text.bodySmall),
        const SizedBox(height: 6),
        FutureBuilder(
          future: _allowed,
          // For a new rule, the question has perhaps not been asked yet.
          builder: (_, allowed) => Text(
            editing && allowed.data == false ? t.remindersOff : t.reminderHelp,
            style: text.bodySmall,
          ),
        ),
        if (editing) ...[
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: _saving ? null : _delete,
            child: Text(t.deleteRecurring),
          ),
          const SizedBox(height: 6),
          Text(t.deleteRecurringHelp, style: text.bodySmall),
        ],
      ],
    );
  }
}
