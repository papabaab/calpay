import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/entry_repository.dart' show EntryKind;
import '../../core/data/providers.dart';
import '../../core/data/recurring_repository.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import 'plan_page.dart';

String _signed(EntryKind kind, int amount, AppLocalizations t) =>
    formatSigned(kind == EntryKind.expense ? -amount : amount, t.localeName);

int _daysBetween(Day from, Day to) => to.utc.difference(from.utc).inDays;

/// Says what was done, with a way back.
void sayWithUndo(
  ScaffoldMessengerState messenger,
  AppLocalizations t,
  String text,
  Future<void> Function() undo,
) {
  void show(SnackBar bar) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(bar);
  show(
    SnackBar(
      content: Text(text),
      persist: false,
      duration: const Duration(seconds: 8),
      action: SnackBarAction(
        label: t.cancel,
        onPressed: () async {
          try {
            await undo();
          } catch (_) {
            show(SnackBar(content: Text(t.undoFailed)));
          }
        },
      ),
    ),
  );
}

/// A due date that waits for an answer.
class PendingCard extends ConsumerStatefulWidget {
  const PendingCard(this.item, {super.key});
  final PendingItem item;

  @override
  ConsumerState<PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends ConsumerState<PendingCard> {
  bool _busy = false;

  PendingItem get _item => widget.item;

  Future<void> _answer({bool skip = false, int? amount, Day? day}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Read now: the card leaves the screen as soon as it is answered.
    final repository = ref.read(recurringRepositoryProvider);
    final budgets = ref.read(budgetRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      skip
          ? await repository.skip(_item.id)
          : await repository.confirm(_item.id, amount: amount, day: day);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.answerFailed)));
      return;
    }
    final news = skip ? null : await budgetNews(budgets, t);
    if (!messenger.mounted || container.read(lockProvider)) return;
    sayWithUndo(
      messenger,
      t,
      [
        skip
            ? t.dueSkipped(_item.label)
            : t.dueConfirmed(
                _item.label,
                formatFcfa(amount ?? _item.amount, t.localeName),
              ),
        ?news,
      ].join('\n'),
      () async {
        await repository.undo(_item.id);
        await budgetNews(budgets, t); // only noted again
      },
    );
  }

  Future<void> _change() async {
    final other = await showSheet<({int amount, Day day})>(
      context,
      (_) => _ConfirmSheet(_item),
    );
    if (other != null && mounted) {
      await _answer(amount: other.amount, day: other.day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.ink, width: 2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              children: [
                Text(_item.label, style: text.titleMedium),
                Text(
                  _signed(_item.kind, _item.amount, t),
                  style: text.titleMedium,
                ),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    t.dueSince(
                      _daysBetween(_item.dueOn, today),
                      formatShortDay(_item.dueOn, t.localeName),
                      _item.account,
                    ),
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _answer,
                  child: Text(t.confirm, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _answer(skip: true),
                  child: Text(t.skip, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: _busy ? null : _change,
            child: Text(t.otherAmount, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// Confirms with what was really paid. The rule keeps its own amount.
class _ConfirmSheet extends ConsumerStatefulWidget {
  const _ConfirmSheet(this.item);
  final PendingItem item;

  @override
  ConsumerState<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends ConsumerState<_ConfirmSheet> {
  late final _amount = TextEditingController(
    text: formatTyped(widget.item.amount),
  );
  late Day _day = widget.item.dueOn;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SheetBody(
      title: widget.item.label,
      actions: [
        FilledButton(
          onPressed: () {
            final amount = parseAmount(_amount.text, Currency.xof);
            if (amount == null) {
              setState(() => _error = t.invalidBudget);
            } else {
              Navigator.pop(context, (amount: amount, day: _day));
            }
          },
          child: Text(t.confirm),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(t.amount, child: AmountField(_amount, error: _error)),
        Labeled(
          t.date,
          child: DayField(
            day: _day,
            today: ref.watch(todayProvider),
            onPick: (d) => setState(() => _day = d),
          ),
        ),
        Text(t.onlyThisTime, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// The next due date of a rule. A touch opens the rule.
class UpcomingRow extends ConsumerWidget {
  const UpcomingRow(this.rule, {super.key});
  final RecurringRule rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final d = rule.draft;
    final days = _daysBetween(ref.watch(todayProvider), d.next);
    return MergeSemantics(
      child: InkWell(
        onTap: () => context.push('/recurring?id=${rule.id}'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: '${d.label} ',
                    children: [
                      TextSpan(
                        text: days > 31
                            ? formatShortDay(d.next, t.localeName)
                            : t.dueIn(days),
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _signed(d.kind, d.amount, t),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
