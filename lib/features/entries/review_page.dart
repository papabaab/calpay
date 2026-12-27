import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/ai/quick_list.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../plan/plan_page.dart';

/// What the AI proposes, and the text it comes from.
typedef Review = ({EntrySource source, String text, List<Proposal> proposals});

/// Nothing proposed by the AI is saved without this page. Closes with true once
/// the entries are saved.
class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage(this.review, {super.key});
  final Review review;

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

/// A proposal while the owner corrects it.
class _Draft {
  _Draft(Proposal p)
    : kind = p.kind,
      day = p.day,
      accountId = p.accountId,
      categoryId = p.categoryId,
      label = TextEditingController(text: p.label),
      amount = TextEditingController(
        text: p.amount == null ? '' : formatTyped(p.amount!),
      ),
      open = p.kind == null || p.amount == null || p.day == null;
  EntryKind? kind;
  Day? day;
  String? accountId;
  String? categoryId; // null: "À classer"
  final TextEditingController label;
  final TextEditingController amount;
  bool keep = true;

  /// Shows the fields that are rarely corrected.
  bool open;

  int? get value => parseAmount(amount.text, Currency.xof);
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  late final _drafts = [for (final p in widget.review.proposals) _Draft(p)];
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    for (final d in _drafts) {
      d.label.dispose();
      d.amount.dispose();
    }
    super.dispose();
  }

  /// What stops this draft from being saved, or null.
  String? _problem(_Draft d, List<AccountInfo> accounts, AppLocalizations t) {
    if (d.kind == null) return t.draftKind;
    if (d.value == null) return t.draftAmount;
    final day = d.day;
    if (day == null) return t.draftDay;
    final account = accounts.where((a) => a.id == d.accountId).firstOrNull;
    if (account == null) return t.draftAccount;
    if (day.isBefore(account.openedOn)) {
      return t.draftTooEarly(
        account.name,
        formatShortDay(account.openedOn, t.localeName),
      );
    }
    return null;
  }

  Future<void> _save(List<_Draft> kept) async {
    if (_saving) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref.read(entryRepositoryProvider).saveAll([
        for (final d in kept)
          EntryDraft(
            kind: d.kind!,
            accountId: d.accountId!,
            amount: d.value!,
            occurredOn: d.day!,
            splits: [(categoryId: d.categoryId, amount: d.value!)],
            note: d.label.text,
            source: widget.review.source,
          ),
      ]);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
      return;
    }
    // Outside the try: once saved, nothing may report a failure.
    if (!mounted) return;
    final news = await budgetNews(ref.read(budgetRepositoryProvider), t);
    // Locked in the meantime: the message would show figures.
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text([t.draftsSaved(kept.length), ?news].join('\n')),
          duration: Duration(seconds: news == null ? 4 : 8),
        ),
      );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final accounts = [
      for (final a in ref.watch(accountsProvider).value ?? <AccountInfo>[])
        if (!a.archived && a.kind != AccountKind.crypto) a,
    ];
    final kept = [
      for (final d in _drafts)
        if (d.keep) d,
    ];
    final complete = kept.every((d) => _problem(d, accounts, t) == null);
    // Expenses and income together have no useful total.
    final total = complete && kept.map((d) => d.kind).toSet().length == 1
        ? kept.fold<int>(0, (sum, d) => sum + d.value!)
        : null;
    // Once Save is tapped, only the save closes the page: whoever opened it must
    // know that the entries exist.
    return PopScope(
      canPop: !_saving,
      child: SubPage(
        title: t.reviewTitle,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_failed) ProblemText(t.saveProblem),
            if (!complete) ProblemText(t.draftsIncomplete),
            FilledButton(
              onPressed: complete && kept.isNotEmpty && !_saving
                  ? () => _save(kept)
                  : null,
              child: Text(
                kept.isEmpty
                    ? t.draftsNone
                    : [
                        t.draftsSave(kept.length),
                        if (total != null) formatFcfa(total, t.localeName),
                      ].join(', '),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.reviewText, style: text.bodySmall),
                Text(widget.review.text, style: text.titleSmall),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(t.reviewIntro, style: text.bodySmall),
          const SizedBox(height: 12),
          for (final d in _drafts) _card(d, accounts, t),
        ],
      ),
    );
  }

  Widget _card(_Draft d, List<AccountInfo> accounts, AppLocalizations t) {
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final income = d.kind == EntryKind.income;
    final toSort = income
        ? BuiltInCategory.toSortIncome
        : BuiltInCategory.toSortExpense;
    final problem = d.keep ? _problem(d, accounts, t) : null;
    final doubt =
        d.keep &&
        d.kind != null &&
        (d.categoryId == null || d.categoryId == toSort);
    final typed = d.label.text.trim();
    final name = typed.isEmpty ? t.draftUnnamed : typed;
    final figure = d.value == null
        ? null
        : OneLine(
            income
                ? formatSigned(d.value!, t.localeName)
                : formatNumber(d.value!, t.localeName),
            text.titleMedium,
          );
    // Under the name when text is large, as in [Pair].
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    return Container(
      key: ObjectKey(d),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 12),
      decoration: BoxDecoration(
        border: Border.all(
          color: problem != null || doubt ? AppColors.ink : AppColors.line,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                label: t.draftKeep(name),
                child: Checkbox(
                  value: d.keep,
                  onChanged: (v) => setState(() => d.keep = v!),
                  activeColor: AppColors.yellow,
                  checkColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.ink, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: text.titleSmall),
                    Text(
                      [
                        if (income) t.income,
                        if (d.day case final day?)
                          day == today
                              ? t.today
                              : formatShortDay(day, t.localeName),
                      ].join(', '),
                      style: text.bodySmall,
                    ),
                    if (figure != null && large) figure,
                  ],
                ),
              ),
              if (figure != null && !large) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: figure,
                ),
              ],
              IconButton(
                onPressed: () => setState(() => d.open = !d.open),
                tooltip: t.draftEdit(name),
                icon: Icon(
                  d.open ? Icons.expand_less_rounded : Icons.edit_outlined,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.open) ...[
                  Segments(
                    label: t.draftType,
                    items: [
                      (id: EntryKind.expense.name, name: t.expense),
                      (id: EntryKind.income.name, name: t.income),
                    ],
                    selected: d.kind?.name,
                    onPick: (id) => setState(() {
                      if (d.kind?.name == id) return;
                      d.kind = EntryKind.values.byName(id);
                      d.categoryId = null; // each kind has its own
                    }),
                  ),
                  const SizedBox(height: 12),
                  Pair(
                    Labeled(
                      t.amount,
                      child: AmountField(
                        d.amount,
                        onChanged: () => setState(() {}),
                      ),
                    ),
                    Labeled(
                      t.date,
                      child: DayField(
                        day: d.day,
                        today: today,
                        onPick: (day) => setState(() => d.day = day),
                      ),
                    ),
                  ),
                  Labeled(
                    t.note,
                    child: TextField(
                      controller: d.label,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
                Pair(
                  Picker(
                    semanticLabel: t.draftCategoryOf(name),
                    items: [
                      for (final c in categories)
                        if (!c.archived &&
                            d.kind != null &&
                            (c.kind == CategoryKind.income) == income)
                          (id: c.id, name: c.name),
                    ],
                    selected: d.categoryId ?? toSort,
                    onPick: (id) => setState(() => d.categoryId = id),
                  ),
                  Picker(
                    semanticLabel: t.draftAccountOf(name),
                    items: [for (final a in accounts) (id: a.id, name: a.name)],
                    selected: d.accountId,
                    onPick: (id) => setState(() => d.accountId = id),
                  ),
                ),
                if (problem ?? (doubt ? t.draftDoubt : null) case final note?)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(note, style: text.labelLarge),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
