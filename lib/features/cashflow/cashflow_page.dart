import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../backup/backup_section.dart';

typedef _Flow = ({int moneyIn, int moneyOut});

_Flow _sum(Iterable<DayFlow> days) => (
  moneyIn: days.fold(0, (sum, d) => sum + d.moneyIn),
  moneyOut: days.fold(0, (sum, d) => sum + d.moneyOut),
);

/// Home: what came in and went out during a day, a week, a month or a year.
class CashflowPage extends ConsumerStatefulWidget {
  const CashflowPage({super.key});

  @override
  ConsumerState<CashflowPage> createState() => _CashflowPageState();
}

class _CashflowPageState extends ConsumerState<CashflowPage> {
  PeriodKind _kind = PeriodKind.month;
  Day? _day; // a day of the period shown. null: today

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final period = Period.containing(_kind, _day ?? today);
    final days = ref.watch(daysProvider(period));
    final totals = ref.watch(categoryTotalsProvider(period));
    void show(Period p) =>
        setState(() => _day = p.contains(today) ? null : p.first);

    return TabPage(
      title: t.navCashflow,
      children: [
        const BackupReminder(),
        if (ref.watch(openReceiptsProvider).value?.length case final n?
            when n > 0) ...[
          RowLink(t.openReceipts(n), onTap: () => context.push('/receipts')),
          const SizedBox(height: 13),
        ],
        Segments(
          label: t.period,
          items: [
            (id: PeriodKind.day.name, name: t.day),
            (id: PeriodKind.week.name, name: t.week),
            (id: PeriodKind.month.name, name: t.month),
            (id: PeriodKind.year.name, name: t.year),
          ],
          selected: _kind.name,
          onPick: (k) => setState(() {
            _kind = PeriodKind.values.byName(k);
            _day = null;
          }),
        ),
        const SizedBox(height: 13),
        if (days.hasError || totals.hasError)
          LoadFailed(
            onRetry: () {
              ref.invalidate(daysProvider(period));
              ref.invalidate(categoryTotalsProvider(period));
            },
          )
        else ...[
          _Summary(
            period: period,
            flow: days.hasValue ? _sum(days.requireValue) : null,
            onPrevious: () => show(period.previous),
            onNext: period.contains(today) ? null : () => show(period.next),
          ),
          if (days.value case final value?)
            if (value.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(t.nothingInPeriod),
              )
            else if (period.parts.isNotEmpty)
              _Chart(period: period, days: value),
          if (totals.value case final value?)
            _Categories(
              period: period,
              totals: [
                for (final c in value)
                  if (c.kind == CategoryKind.expense) c,
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push(entriesAddress(period)),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                t.allEntries,
                style: const TextStyle(decoration: TextDecoration.underline),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

String entriesAddress(Period period, {String? category}) =>
    '/entries?kind=${period.kind.name}&day=${period.first.iso}'
    '${category == null ? '' : '&category=$category'}';

class _Summary extends StatelessWidget {
  const _Summary({
    required this.period,
    required this.flow,
    required this.onPrevious,
    required this.onNext,
  });
  final Period period;
  final _Flow? flow;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: AppColors.ink);
    final flow = this.flow;

    Widget side(String label, int? amount, Color color) => Expanded(
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Key(color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: small),
                  if (amount == null)
                    OneLine('', text.titleSmall)
                  else
                    HideableAmount(
                      formatNumber(amount, t.localeName),
                      text.titleSmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.periodNet(formatPeriod(period, t.localeName)),
                        style: small,
                      ),
                      if (flow == null)
                        OneLine('', text.headlineLarge)
                      else
                        HideableAmount(
                          '${formatSigned(flow.moneyIn - flow.moneyOut, t.localeName)}\u00a0FCFA',
                          text.headlineLarge,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoundButton(
                Icons.chevron_left_rounded,
                label: t.previousPeriod,
                onTap: onPrevious,
              ),
              const SizedBox(width: 8),
              RoundButton(
                Icons.chevron_right_rounded,
                label: t.nextPeriod,
                onTap: onNext,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              side(t.moneyIn, flow?.moneyIn, AppColors.ink),
              const SizedBox(width: 12),
              side(t.moneyOut, flow?.moneyOut, AppColors.yellow),
              const SizedBox(width: 8),
              const AmountsEye(),
            ],
          ),
        ],
      ),
    );
  }
}

/// Income is a full square, expenses an outlined one: not only a colour.
class _Key extends StatelessWidget {
  const _Key(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 14,
    margin: const EdgeInsets.only(top: 3, right: 8),
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: AppColors.ink, width: 1.5),
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _Chart extends ConsumerWidget {
  const _Chart({required this.period, required this.days});
  final Period period;
  final List<DayFlow> days;

  static const _height = 88.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final shown = ref.watch(amountsShownProvider);
    String said(int amount) =>
        shown ? formatFcfa(amount, t.localeName) : t.amountHidden;
    final parts = [
      for (final p in period.parts)
        (period: p, flow: _sum(days.where((d) => p.contains(d.day)))),
    ];
    final highest = parts.fold(
      1,
      (m, p) => max(m, max(p.flow.moneyIn, p.flow.moneyOut)),
    );
    Widget bar(int amount, Color color) => Expanded(
      child: Container(
        height: amount == 0 ? 0 : max(3, amount / highest * _height),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: AppColors.ink, width: 1.5),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.only(bottom: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in parts)
            Expanded(
              child: Semantics(
                label: t.barLabel(
                  formatPeriod(p.period, t.localeName),
                  said(p.flow.moneyIn),
                  said(p.flow.moneyOut),
                ),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      SizedBox(
                        height: _height,
                        width: 44,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            bar(p.flow.moneyIn, AppColors.ink),
                            const SizedBox(width: 2),
                            bar(p.flow.moneyOut, AppColors.yellow),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      OneLine(
                        formatBar(p.period, t.localeName),
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.period, required this.totals});
  final Period period;
  final List<CategoryTotal> totals;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox(height: 8);
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final all = totals.fold(0, (sum, c) => sum + c.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(t.whereMoneyWent, style: text.titleMedium),
        ),
        const SizedBox(height: 4),
        for (final c in totals)
          MergeSemantics(
            child: InkWell(
              onTap: () => context.push(entriesAddress(period, category: c.id)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(c.name)),
                        const SizedBox(width: 10),
                        Text(
                          '${(c.amount * 100 / all).round()}\u00a0%',
                          style: text.bodySmall,
                        ),
                        const SizedBox(width: 14),
                        HideableAmount(
                          formatNumber(c.amount, t.localeName),
                          text.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 8,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: c.amount / all,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            border: Border.all(
                              color: AppColors.ink,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
