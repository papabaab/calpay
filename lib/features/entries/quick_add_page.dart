import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';

/// The only screen of the locked app: an amount, an account, Save. The category
/// can wait. It never shows a balance or a past entry.
class QuickAddPage extends ConsumerStatefulWidget {
  const QuickAddPage({super.key});

  @override
  ConsumerState<QuickAddPage> createState() => _QuickAddPageState();
}

class _QuickAddPageState extends ConsumerState<QuickAddPage> {
  static const _maxDigits = 9;

  String _digits = '';
  String? _accountId; // null: the last used one
  String? _categoryId;
  bool _saving = false;

  /// Shown in the page: a floating message would cover the Save button.
  ({String text, bool failed})? _message;

  int get _amount => int.tryParse(_digits) ?? 0;

  void _type(String key) {
    final next = (_digits + key).replaceFirst(RegExp('^0+'), '');
    if (next.length > _maxDigits) return;
    HapticFeedback.selectionClick();
    setState(() {
      _digits = next;
      _message = null;
    });
  }

  void _erase() {
    if (_digits.isEmpty) return;
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  Future<void> _save(String accountId, String categoryName) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    final t = AppLocalizations.of(context);
    try {
      await ref
          .read(entryRepositoryProvider)
          .save(
            EntryDraft(
              kind: EntryKind.expense,
              accountId: accountId,
              amount: _amount,
              occurredOn: Day.of(ref.read(clockProvider)()),
              splits: [(categoryId: _categoryId, amount: _amount)],
            ),
          );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _message = (text: t.saveFailed, failed: true);
      });
      return;
    }
    // Outside the try: once saved, nothing may report a failure, or the owner
    // would record the expense twice.
    if (!mounted) return;
    final amount = formatFcfa(_amount, t.localeName);
    setState(() {
      _message = (text: t.savedAs(amount, categoryName), failed: false);
      _digits = '';
      _categoryId = null;
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final accounts = ref.watch(accountNamesProvider).value ?? const [];
    final noAccounts =
        ref.watch(accountNamesProvider).hasValue && accounts.isEmpty;
    final categories =
        ref.watch(expenseCategoryNamesProvider).value ?? const [];
    final account = _accountId ?? accounts.firstOrNull?.id;
    final keypad = _Keypad(onDigit: _type, onErase: _erase);
    // Below this height (landscape, split screen) a fixed keypad would leave no
    // room for the rest, so it scrolls with it.
    final fixedKeypad = MediaQuery.heightOf(context) >= 600;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'Calpay',
                                    style: text.headlineMedium,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton.icon(
                                onPressed: () => unlockApp(context, ref),
                                icon: const Icon(Icons.lock_outline, size: 18),
                                label: Text(t.unlock),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  shape: const StadiumBorder(),
                                  textStyle: text.labelLarge,
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_message case final m?)
                                    _Message(m.text, failed: m.failed)
                                  else
                                    Text(t.newExpense, style: text.bodySmall),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        formatNumber(_amount, t.localeName),
                                        key: const Key('amount'),
                                        style: text.displayLarge?.copyWith(
                                          color: _amount == 0
                                              ? AppColors.muted
                                              : AppColors.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    t.amountCaption(t.today),
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (noAccounts)
                            Text(t.noAccounts, textAlign: TextAlign.center)
                          else
                            Segments(
                              label: t.paidWith,
                              items: accounts,
                              selected: account,
                              onPick: (id) => setState(() => _accountId = id),
                            ),
                          const SizedBox(height: 10),
                          _CategoryPicker(
                            categories: categories,
                            selected: _categoryId,
                            onPick: (id) => setState(
                              () => _categoryId = id == _categoryId ? null : id,
                            ),
                          ),
                          if (!fixedKeypad) ...[
                            const SizedBox(height: 8),
                            keypad,
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Save and the keypad stay on screen: a long list of categories
            // scrolls above them.
            if (fixedKeypad)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: keypad,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                onPressed: _amount == 0 || account == null || _saving
                    ? null
                    : () => _save(
                        account,
                        categories
                                .where((c) => c.id == _categoryId)
                                .firstOrNull
                                ?.name ??
                            t.catToSort,
                      ),
                child: Text(t.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {required this.failed});
  final String text;
  final bool failed;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            failed ? Icons.error_outline : Icons.check_rounded,
            size: 20,
            color: failed ? AppColors.danger : AppColors.ink,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    ),
  );
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.categories,
    required this.selected,
    required this.onPick,
  });
  final List<NamedItem> categories;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: AppLocalizations.of(context).categoryOptional,
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in categories)
          Choice(
            label: c.name,
            selected: c.id == selected,
            onTap: () => onPick(c.id),
            radius: 24,
            color: c.id == selected ? AppColors.yellow : Colors.white,
            border: c.id == selected ? AppColors.ink : AppColors.line,
          ),
      ],
    ),
  );
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onErase});
  final ValueChanged<String> onDigit;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget key(Widget child, VoidCallback onTap) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(height: 50, child: Center(child: child)),
          ),
        ),
      ),
    );
    Widget digit(String d) => key(
      Text(
        d,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 24),
        textScaler: TextScaler.noScaling, // already large, must fit its key
      ),
      () => onDigit(d),
    );
    return Column(
      children: [
        for (final row in const ['123', '456', '789'])
          Row(children: [for (final d in row.split('')) digit(d)]),
        Row(
          children: [
            digit('000'),
            digit('0'),
            key(
              Icon(Icons.backspace_outlined, semanticLabel: t.deleteLastDigit),
              onErase,
            ),
          ],
        ),
      ],
    );
  }
}
