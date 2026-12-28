import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/ai/gateway.dart';
import '../../core/ai/quick_list.dart';
import '../../core/ai/receipt.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/category_repository.dart';
import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/data/receipt_repository.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import '../assistant/assistant_page.dart' show aiProblemText;
import '../plan/plan_page.dart';
import '../receipts/photo.dart';
import '../receipts/queue.dart';

/// Adds an expense, an income or a transfer, or changes the one called [id].
/// With a [receiptId], the expense of a receipt, which the AI fills in.
class EntryFormPage extends ConsumerStatefulWidget {
  const EntryFormPage({
    super.key,
    this.id,
    this.kind = EntryKind.expense,
    this.receiptId,
  });
  final String? id;
  final String? receiptId;
  final EntryKind kind;

  @override
  ConsumerState<EntryFormPage> createState() => _EntryFormPageState();
}

/// One line of the split editor.
class _Part {
  _Part(this.categoryId, [String amount = ''])
    : amount = TextEditingController(text: amount);
  String categoryId;
  final TextEditingController amount;
}

class _EntryFormPageState extends ConsumerState<EntryFormPage> {
  late EntryKind _kind = widget.kind;
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _fcfa = TextEditingController();
  final _fee = TextEditingController();
  final _merchant = TextEditingController();
  final _note = TextEditingController();
  Currency _currency = Currency.xof;
  String? _accountId; // null: the last used one
  String? _toAccountId; // null: the first other one
  String? _categoryId; // null: "À classer"
  Day? _day; // null: today
  final _parts = <_Part>[]; // empty: a single category
  EntryDraft? _old; // the entry being changed
  String? _problem;
  bool _saving = false;

  // For a receipt only.
  ReceiptDetail? _receipt;
  bool _reading = false;
  int _attempt = 0; // an answer that comes too late is ignored
  ReceiptProposal? _proposal;
  AiProblem? _aiProblem;
  bool _dayUnknown = false; // not read: today would be a guess

  bool get _transfer => _kind == EntryKind.transfer;
  bool get _foreign => !_transfer && _currency != Currency.xof;
  String get _locale => AppLocalizations.of(context).localeName;
  String get _toSort => _kind == EntryKind.income
      ? BuiltInCategory.toSortIncome
      : BuiltInCategory.toSortExpense;

  int? get _typed =>
      parseAmount(_amount.text, _transfer ? Currency.xof : _currency);
  int? get _total => _foreign ? parseAmount(_fcfa.text, Currency.xof) : _typed;
  int? get _feeAmount => _fee.text.trim().isEmpty ? 0 : parseBalance(_fee.text);

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load(widget.id!);
    if (widget.receiptId case final id?) _openReceipt(id);
  }

  @override
  void dispose() {
    for (final c in [_amount, _rate, _fcfa, _fee, _merchant, _note]) {
      c.dispose();
    }
    for (final p in _parts) {
      p.amount.dispose();
    }
    super.dispose();
  }

  Future<void> _load(String id) async {
    final EntryDraft d;
    try {
      d = await ref.read(entryRepositoryProvider).load(id);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = AppLocalizations.of(context).entryGone);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _old = d;
      _kind = d.kind;
      _accountId = d.accountId;
      _toAccountId = d.toAccountId;
      _day = d.occurredOn;
      _merchant.text = d.merchant ?? '';
      _note.text = d.note ?? '';
      if (d.fee > 0) _fee.text = formatTyped(d.fee);
      if (d.foreign case final f?) {
        _currency = f.currency;
        _amount.text = formatDecimal(f.amount, f.currency.decimals, _locale);
        _rate.text = formatDecimal(f.rateMicros, 6, _locale, trim: true);
        // As saved, never calculated again: the owner may have changed it.
        _fcfa.text = formatTyped(d.amount);
      } else {
        _amount.text = formatTyped(d.amount);
      }
      if (d.splits.length > 1) {
        _parts.addAll([
          for (final s in d.splits) _Part(s.categoryId!, formatTyped(s.amount)),
        ]);
      } else {
        _categoryId = d.splits.firstOrNull?.categoryId;
      }
    });
  }

  Future<void> _openReceipt(String id) async {
    ReceiptDetail? receipt;
    try {
      receipt = await ref.read(receiptRepositoryProvider).load(id);
    } catch (_) {}
    if (!mounted) return;
    if (receipt == null) {
      setState(() => _problem = AppLocalizations.of(context).receiptGone);
      return;
    }
    // Entered before the receipt could be read: that entry is changed.
    if (receipt.entryId case final entryId?) {
      await _load(entryId);
      if (!mounted) return;
    }
    if (receipt.status == ReceiptStatus.queued) {
      setState(() => _receipt = receipt);
      await _read();
    } else {
      await _show(receipt);
    }
  }

  /// Asks the AI, or waits for the answer it is already preparing.
  Future<void> _read() async {
    final id = widget.receiptId!;
    final receipts = ref.read(receiptRepositoryProvider);
    final queue = ref.read(receiptQueueProvider.notifier);
    final attempt = ++_attempt;
    setState(() {
      _reading = true;
      _aiProblem = null;
    });
    AiProblem? problem;
    ReceiptDetail? receipt;
    try {
      if (_receipt!.status != ReceiptStatus.queued) await receipts.retry(id);
      problem = await queue.read(id);
      receipt = await receipts.load(id);
    } catch (_) {
      problem = AiProblem.unavailable;
    }
    if (problem == null || problem == AiProblem.unusable) {
      unawaited(queue.run()); // the others
    }
    // Filled in by hand in the meantime: the answer waits in the list.
    if (!mounted || attempt != _attempt) return;
    _aiProblem = problem;
    await _show(receipt ?? _receipt!, attempt: attempt);
  }

  Future<void> _show(ReceiptDetail receipt, {int? attempt}) async {
    final today = ref.read(todayProvider);
    ReceiptProposal? read;
    if (receipt.answer case final answer?) {
      try {
        final categories = await ref.read(categoriesProvider.future);
        read = readReceipt(
          answer,
          categoriesForAi(categories, CategoryKind.expense),
          today,
        );
      } catch (_) {} // shown as not read
    }
    if (!mounted || attempt != null && attempt != _attempt) return;
    setState(() {
      _reading = false;
      _receipt = receipt;
      if (read != null) _fill(read);
    });
  }

  /// Whether the AI has nothing more to say. Otherwise the receipt stays in the
  /// queue, and its answer will change this same entry.
  bool get _receiptDone =>
      _proposal != null ||
      _receipt?.status == ReceiptStatus.failed ||
      _aiProblem == AiProblem.off;

  Future<void> _keepMine() async {
    final t = AppLocalizations.of(context);
    try {
      await ref.read(receiptRepositoryProvider).finish(widget.receiptId!);
    } catch (_) {
      if (mounted) setState(() => _problem = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _eraseReceipt(ReceiptDetail receipt) async {
    final t = AppLocalizations.of(context);
    final sure = await _confirmErase(
      context,
      title: t.eraseReceiptTitle,
      body: receipt.entryId == null ? t.eraseReceiptBody : t.erasePhotoBody,
      action: t.eraseReceipt,
    );
    if (!sure || !mounted) return;
    try {
      await ref.read(receiptRepositoryProvider).erase(widget.receiptId!);
    } catch (_) {
      if (mounted) setState(() => _problem = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  /// The amount and the day come from the receipt. The rest, and what was not
  /// read, stays as the owner left it.
  void _fill(ReceiptProposal r) {
    _proposal = r;
    // Not chosen by the owner yet.
    final toSort = _categoryId == null || _categoryId == _toSort;
    if (_merchant.text.trim().isEmpty) _merchant.text = r.merchant;
    var same = true;
    if (r.total case final total?) {
      // The value in FCFA may have been corrected by hand.
      same = _currency == r.currency && _typed == total;
      _currency = r.currency;
      _amount.text = _foreign
          ? formatDecimal(total, _currency.decimals, _locale)
          : formatTyped(total);
    }
    _dayUnknown = r.day == null && _day == null;
    _day = r.day ?? _day;
    if (toSort && _parts.isEmpty) {
      _categoryId = r.categoryId ?? _categoryId;
      _parts.addAll([
        for (final s in r.splits)
          _Part(s.categoryId ?? _toSort, formatTyped(s.amount)),
      ]);
    }
    // Finds the last rate, then converts.
    if (_foreign && !same) unawaited(_pickCurrency(_currency.name));
  }

  /// Runs when the amount or the rate is typed.
  void _convert() => setState(() {
    if (!_foreign) return;
    final amount = _typed;
    final rate = parseRate(_rate.text);
    final value = amount == null || rate == null
        ? 0
        : toFcfa(amount, _currency, rate);
    _fcfa.text = value > 0 && value <= maxAmount ? formatTyped(value) : '';
  });

  Future<void> _pickCurrency(String name) async {
    final currency = Currency.values.byName(name);
    setState(() => _currency = currency);
    if (_foreign) {
      final rate = await ref.read(entryRepositoryProvider).lastRate(currency);
      if (!mounted || _currency != currency) return;
      _rate.text = rate == null
          ? ''
          : formatDecimal(rate, 6, _locale, trim: true);
    }
    _convert();
  }

  void _pickKind(String name) => setState(() {
    _kind = EntryKind.values.byName(name);
    _categoryId = null;
    _problem = null;
    _clearParts();
  });

  void _clearParts() {
    for (final p in _parts) {
      p.amount.dispose();
    }
    _parts.clear();
  }

  /// What is wrong with the parts, or null when they equal the total.
  String? _splitProblem(AppLocalizations t) {
    if (_parts.isEmpty) return null;
    final amounts = [
      for (final p in _parts) parseAmount(p.amount.text, Currency.xof) ?? 0,
    ];
    final left = (_total ?? 0) - amounts.fold<int>(0, (a, b) => a + b);
    if (left > 0) return t.splitLeft(formatFcfa(left, t.localeName));
    if (left < 0) return t.splitOver(formatFcfa(-left, t.localeName));
    return amounts.contains(0) ? t.splitEmpty : null;
  }

  EntryDraft? _draft(String? accountId, String? toAccountId) {
    final total = _total;
    final fee = _feeAmount;
    final rate = parseRate(_rate.text);
    if (total == null || accountId == null || _dayUnknown) return null;
    if (_foreign && (_typed == null || rate == null)) return null;
    if (_transfer &&
        (toAccountId == null ||
            toAccountId == accountId ||
            fee == null ||
            fee < 0)) {
      return null;
    }
    return EntryDraft(
      kind: _kind,
      accountId: accountId,
      toAccountId: _transfer ? toAccountId : null,
      amount: total,
      fee: _transfer ? fee! : 0,
      occurredOn: _day ?? ref.read(todayProvider),
      splits: _transfer
          ? const []
          : _parts.isEmpty
          ? [(categoryId: _categoryId, amount: total)]
          : [
              for (final p in _parts)
                (
                  categoryId: p.categoryId,
                  amount: parseAmount(p.amount.text, Currency.xof) ?? 0,
                ),
            ],
      foreign: _foreign
          ? (currency: _currency, amount: _typed!, rateMicros: rate!)
          : null,
      merchant: _transfer ? null : _merchant.text,
      note: _note.text,
      source: widget.receiptId == null
          ? EntrySource.manual
          : EntrySource.receipt,
    );
  }

  Future<void> _save(EntryDraft draft) async {
    if (_saving) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await ref
          .read(entryRepositoryProvider)
          .save(
            draft,
            id: widget.id,
            receiptId: widget.receiptId,
            receiptDone: _receiptDone,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e case EntryRejected(
        reason: Rejection.beforeOpening,
        :final accountId?,
      )) {
        await _offerNewOpening(draft, accountId);
        return;
      }
      setState(
        () => _problem = switch (e) {
          EntryRejected(reason: Rejection.futureDate) => t.futureDate,
          EntryRejected(reason: Rejection.notFound) => t.entryGone,
          _ => t.saveProblem,
        },
      );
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
          content: Text([t.entrySaved, ?news].join('\n')),
          duration: Duration(seconds: news == null ? 4 : 8),
        ),
      );
    Navigator.pop(context);
  }

  Future<void> _offerNewOpening(EntryDraft draft, String accountId) async {
    final accounts = await ref.read(accountsProvider.future);
    if (!mounted) return;
    final account = accounts.firstWhere((a) => a.id == accountId);
    final change = draft.effectOn(accountId) - (_old?.effectOn(accountId) ?? 0);
    final changed = await showSheet<bool>(
      context,
      (_) => _OpeningSheet(
        account: account,
        day: draft.occurredOn,
        suggested: account.openingBalance - change,
      ),
    );
    if ((changed ?? false) && mounted) await _save(draft);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final all = ref.watch(accountsProvider).value ?? const <AccountInfo>[];
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryInfo>[];
    final today = ref.watch(todayProvider);
    final lastUsed = ref.watch(accountNamesProvider).value?.firstOrNull?.id;
    final editing = widget.id != null;

    // What is archived leaves the lists, except what this entry already uses.
    List<NamedItem> accounts(String? used) => [
      for (final a in all)
        if (a.id == used ||
            !a.archived && (_transfer || a.kind != AccountKind.crypto))
          (id: a.id, name: a.name),
    ];
    final wanted = _kind == EntryKind.income
        ? CategoryKind.income
        : CategoryKind.expense;
    List<NamedItem> categoriesWith(String? used) => [
      for (final c in categories)
        if (c.kind == wanted && (!c.archived || c.id == used))
          (id: c.id, name: c.name),
    ];
    final from = accounts(_old?.accountId);
    final accountId = from.any((a) => a.id == _accountId)
        ? _accountId
        : lastUsed ?? from.firstOrNull?.id;
    final toAccountId =
        _toAccountId ??
        accounts(null).where((a) => a.id != accountId).firstOrNull?.id;

    final receipt = _receipt;
    if (widget.receiptId != null && receipt == null) {
      return SubPage(
        title: t.receiptTitle,
        children: [if (_problem case final p?) ProblemText(p)],
      );
    }
    if (receipt != null && _reading) {
      return SubPage(
        title: t.receiptTitle,
        bottom: OutlinedButton(
          onPressed: () => setState(() {
            _attempt++;
            _reading = false;
          }),
          child: Text(t.receiptByHand, textAlign: TextAlign.center),
        ),
        children: [
          ReceiptPhoto(receipt.image),
          const SizedBox(height: 14),
          Semantics(liveRegion: true, child: Text(t.receiptReading)),
        ],
      );
    }

    final splitProblem = _splitProblem(t);
    final ready =
        splitProblem == null && _draft(accountId, toAccountId) != null;

    if (editing && _old == null) {
      return SubPage(
        title: t.editTitle,
        children: [if (_problem case final p?) ProblemText(p)],
      );
    }
    return SubPage(
      title: receipt != null
          ? t.receiptTitle
          : editing
          ? t.editTitle
          : t.addTitle,
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_problem case final p?) ProblemText(p),
          FilledButton(
            // Built when pressed: the note and the shop do not redraw the page.
            onPressed: ready && !_saving
                ? () => _save(_draft(accountId, toAccountId)!)
                : null,
            child: Text(receipt == null ? t.save : t.saveExpense),
          ),
        ],
      ),
      children: [
        if (receipt != null) ..._receiptHeader(receipt, t),
        if (editing) _SavedReceipt(widget.id!),
        if (!editing && receipt == null) ...[
          Segments(
            label: t.addEntry,
            items: [
              (id: EntryKind.expense.name, name: t.expense),
              (id: EntryKind.income.name, name: t.income),
              (id: EntryKind.transfer.name, name: t.transfer),
            ],
            selected: _kind.name,
            onPick: _pickKind,
          ),
          const SizedBox(height: 15),
          if (_kind == EntryKind.expense) const _Shortcuts(),
        ],
        if (ref.watch(accountsProvider).hasValue && from.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(t.noAccounts),
          ),
        // Two labels, so a screen reader finds the currency on its own.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Labeled(
                t.amount,
                child: AmountField(
                  _amount,
                  key: const Key('amount'),
                  decimals: _foreign,
                  autofocus: !editing && receipt == null,
                  onChanged: _convert,
                  style: text.headlineMedium,
                ),
              ),
            ),
            if (!_transfer) ...[
              const SizedBox(width: 8),
              SizedBox(
                // From the size of a text: Android hardly enlarges big sizes, so
                // scaling 106 itself left no room for "FCFA".
                width:
                    106 /
                    16 *
                    MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.4).scale(16),
                child: Labeled(
                  t.currency,
                  child: Picker(
                    items: [
                      for (final c in Currency.values)
                        (id: c.name, name: c.label),
                    ],
                    selected: _currency.name,
                    onPick: _pickCurrency,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_foreign)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Pair(
              Labeled(
                t.rateOf(_currency.label),
                child: AmountField(_rate, decimals: true, onChanged: _convert),
              ),
              Labeled(
                t.savedInFcfa,
                child: AmountField(
                  _fcfa,
                  key: const Key('fcfa'),
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
          ),
        if (_transfer) ...[
          Pair(
            Labeled(
              t.fromAccount,
              child: Picker(
                items: from,
                selected: accountId,
                onPick: (id) => setState(() => _accountId = id),
              ),
            ),
            Labeled(
              t.toAccount,
              child: Picker(
                items: accounts(_old?.toAccountId),
                selected: toAccountId,
                onPick: (id) => setState(() => _toAccountId = id),
              ),
            ),
          ),
          if (accountId == toAccountId) ProblemText(t.sameAccount),
          Labeled(
            t.feeLabel,
            child: AmountField(_fee, onChanged: () => setState(() {})),
          ),
        ] else
          Pair(
            Labeled(
              t.account,
              child: Picker(
                items: from,
                selected: accountId,
                onPick: (id) => setState(() => _accountId = id),
              ),
            ),
            _parts.isNotEmpty
                ? const SizedBox()
                : Labeled(
                    t.category,
                    child: Picker(
                      items: categoriesWith(_categoryId),
                      selected: _categoryId ?? _toSort,
                      onPick: (id) => setState(() => _categoryId = id),
                    ),
                  ),
          ),
        if (_kind == EntryKind.expense) ..._splitEditor(t, categoriesWith),
        Pair(
          Labeled(
            t.date,
            child: DayField(
              day: _dayUnknown ? null : _day ?? today,
              today: today,
              onPick: (d) => setState(() {
                _day = d;
                _dayUnknown = false;
              }),
            ),
          ),
          Labeled(
            t.note,
            child: TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
        ),
        if (!_transfer)
          Labeled(
            t.merchant,
            child: TextField(
              controller: _merchant,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
        if (receipt != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _eraseReceipt(receipt),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(t.eraseReceipt),
            ),
          ),
      ],
    );
  }

  /// The photo, and what the AI made of it.
  List<Widget> _receiptHeader(ReceiptDetail receipt, AppLocalizations t) {
    final text = Theme.of(context).textTheme;
    final read = _proposal;
    final before = _old?.amount;
    final waits = receipt.status == ReceiptStatus.queued;
    final ai = ref.watch(aiAvailableProvider);
    final problem = switch (_aiProblem) {
      _ when !ai => null,
      _ when !waits => t.receiptUnreadable,
      AiProblem.offline => t.receiptOffline,
      final p? => aiProblemText(p, t),
      null => null,
    };
    Widget action(String label, VoidCallback onPressed) => TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(padding: EdgeInsets.zero),
      child: Text(label),
    );
    return [
      ReceiptPhoto(receipt.image),
      const SizedBox(height: 12),
      if (read != null) ...[
        Text(t.receiptIntro, style: text.bodySmall),
        for (final note in [
          if (_typed == null) t.receiptNoTotal,
          if (_dayUnknown) t.receiptNoDay,
          if (read.unclear && _parts.isEmpty) t.receiptNoSplit,
          if (before != null && _total != null && _total != before)
            t.receiptTyped(formatFcfa(before, t.localeName)),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(note, style: text.labelLarge),
          ),
      ] else ...[
        if (problem != null) ProblemText(problem),
        if (_aiProblem == AiProblem.unavailable)
          if (lastAiError case final d?) Text(d, style: text.bodySmall),
        if (waits && _aiProblem != AiProblem.off) Text(t.receiptKept),
      ],
      Wrap(
        spacing: 20,
        children: [
          if (read == null && ai) action(t.retry, _read),
          if (receipt.entryId != null) action(t.receiptKeepMine, _keepMine),
        ],
      ),
      const SizedBox(height: 14),
    ];
  }

  List<Widget> _splitEditor(
    AppLocalizations t,
    List<NamedItem> Function(String? used) categories,
  ) {
    final text = Theme.of(context).textTheme;
    if (_parts.isEmpty) {
      return [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(
              () => _parts.addAll([
                _Part(_categoryId ?? _toSort),
                _Part(_toSort),
              ]),
            ),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.call_split_rounded),
            label: Text(t.splitExpense),
          ),
        ),
        const SizedBox(height: 8),
      ];
    }
    final problem = _splitProblem(t);
    return [
      Text(t.splitTitle, style: text.titleSmall),
      const SizedBox(height: 6),
      for (final (i, p) in _parts.indexed)
        Padding(
          key: ObjectKey(p),
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: Picker(
                  semanticLabel: t.partCategory(i + 1),
                  items: categories(p.categoryId),
                  selected: p.categoryId,
                  onPick: (id) => setState(() => p.categoryId = id),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: AmountField(
                  p.amount,
                  semanticLabel: t.partAmount(i + 1),
                  onChanged: () => setState(() {}),
                ),
              ),
              if (_parts.length > 2)
                IconButton(
                  onPressed: () => setState(() {
                    _parts.remove(p);
                    p.amount.dispose();
                  }),
                  tooltip: t.removePart,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
      Semantics(
        liveRegion: true,
        child: Text(problem ?? t.splitOk, style: text.labelLarge),
      ),
      Wrap(
        spacing: 20,
        children: [
          TextButton(
            onPressed: () => setState(() => _parts.add(_Part(_toSort))),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(t.addPart),
          ),
          TextButton(
            onPressed: () => setState(() {
              _categoryId = _parts.first.categoryId;
              _clearParts();
            }),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(t.noSplit),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ];
  }
}

/// The faster ways to add expenses (mockup): a photo, or a list.
class _Shortcuts extends ConsumerWidget {
  const _Shortcuts();

  Future<void> _photo(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    FocusScope.of(context).unfocus();
    final from = await showSheet<ImageSource>(
      context,
      (context) => SheetBody(
        title: t.receiptPhoto,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            child: Text(t.takePhoto, textAlign: TextAlign.center),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            child: Text(t.choosePhoto, textAlign: TextAlign.center),
          ),
        ],
        children: [if (ref.read(aiAvailableProvider)) Text(t.receiptHelp)],
      ),
    );
    if (from == null || !context.mounted) return;
    final Uint8List? photo;
    try {
      photo = await ref
          .read(lockProvider.notifier)
          .whilePicking(() => ref.read(pickPhotoProvider)(from));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.photoFailed)));
      return;
    }
    if (photo == null || !context.mounted) return;
    context.pushReplacement('/crop', extra: (jpeg: photo));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.soft,
      foregroundColor: AppColors.ink,
    );
    final receipt = FilledButton.icon(
      onPressed: () => _photo(context, ref),
      style: style,
      icon: const Icon(Icons.photo_camera_outlined),
      label: Text(t.receipt),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: !ref.watch(aiAvailableProvider)
          ? SizedBox(width: double.infinity, child: receipt)
          : Pair(
              receipt,
              FilledButton.icon(
                onPressed: () => context.go('/assistant?list'),
                style: style,
                icon: const Icon(Icons.format_list_bulleted_rounded),
                label: Text(t.quickList),
              ),
            ),
    );
  }
}

Future<bool> _confirmErase(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final sure = await showSheet<bool>(
    context,
    (context) => SheetBody(
      title: title,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action, textAlign: TextAlign.center),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).cancel),
        ),
      ],
      children: [Text(body)],
    ),
  );
  return sure ?? false;
}

/// The photo kept with an entry, if it has one, and the way to erase it.
class _SavedReceipt extends ConsumerWidget {
  const _SavedReceipt(this.entryId);
  final String entryId;

  Future<void> _erase(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await _confirmErase(
      context,
      title: t.erasePhotoTitle,
      body: t.erasePhotoBody,
      action: t.erasePhoto,
    );
    if (!sure || !context.mounted) return;
    try {
      await ref.read(receiptRepositoryProvider).eraseOf(entryId);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.saveProblem)));
      return;
    }
    if (context.mounted) ref.invalidate(receiptPhotoProvider(entryId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(receiptPhotoProvider(entryId)).value;
    if (photo == null) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptPhoto(photo),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _erase(context, ref),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(AppLocalizations.of(context).erasePhoto),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The entry is older than its account: offers to make the account start on
/// that day (architecture 8.1, rule 11).
class _OpeningSheet extends ConsumerStatefulWidget {
  const _OpeningSheet({
    required this.account,
    required this.day,
    required this.suggested,
  });
  final AccountInfo account;
  final Day day;
  final int suggested;

  @override
  ConsumerState<_OpeningSheet> createState() => _OpeningSheetState();
}

class _OpeningSheetState extends ConsumerState<_OpeningSheet> {
  late final _balance = TextEditingController(
    text: formatTyped(widget.suggested),
  );
  String? _error;

  @override
  void dispose() {
    _balance.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    final t = AppLocalizations.of(context);
    final balance = parseBalance(_balance.text);
    if (balance == null) {
      setState(() => _error = t.invalidBalance);
      return;
    }
    try {
      await ref
          .read(accountRepositoryProvider)
          .save(
            id: widget.account.id,
            name: widget.account.name,
            kind: widget.account.kind,
            openingBalance: balance,
            openedOn: widget.day,
          );
    } catch (_) {
      if (mounted) setState(() => _error = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final day = formatShortDay(widget.day, t.localeName);
    return SheetBody(
      title: t.openingTitle(
        widget.account.name,
        formatShortDay(widget.account.openedOn, t.localeName),
      ),
      actions: [
        FilledButton(onPressed: _change, child: Text(t.changeOpening)),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Text(t.openingBody(day)),
        const SizedBox(height: 16),
        Labeled(
          t.openingBalance,
          child: AmountField(_balance, signed: true, error: _error),
        ),
        Text(t.openingKeeps, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
