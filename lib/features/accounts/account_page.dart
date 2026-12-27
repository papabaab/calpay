import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import 'accounts_page.dart';

/// Creates an account, or changes the one called [id].
class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, this.id});
  final String? id;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  final _name = TextEditingController();
  final _opening = TextEditingController();
  AccountKind _kind = AccountKind.mobileMoney;
  Day? _openedOn; // null: today
  AccountInfo? _account;
  String? _nameError;
  String? _openingError;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load();
  }

  Future<void> _load() async {
    final all = await ref.read(accountsProvider.future);
    final account = all.where((a) => a.id == widget.id).firstOrNull;
    if (!mounted || account == null) return;
    setState(() {
      _account = account;
      _name.text = account.name;
      _kind = account.kind;
      _openedOn = account.openedOn;
      _opening.text = formatTyped(account.openingBalance);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final name = _name.text.trim();
    final opening = parseBalance(_opening.text);
    setState(() {
      _problem = null;
      _nameError = name.isEmpty || name.length > 60 ? t.invalidName : null;
      _openingError = opening == null ? t.invalidBalance : null;
    });
    if (_nameError != null || opening == null) return;
    try {
      await ref
          .read(accountRepositoryProvider)
          .save(
            id: widget.id,
            name: name,
            kind: _kind,
            openingBalance: opening,
            openedOn: _openedOn ?? ref.read(todayProvider),
          );
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _problem = switch (e) {
          AccountRejected(reason: AccountProblem.futureDate) => t.openingFuture,
          AccountRejected(:final firstEntry?) => t.openingAfterFirst(
            formatShortDay(firstEntry, t.localeName),
          ),
          _ => t.saveProblem,
        },
      );
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _toggleArchived(AccountInfo account) async {
    final t = AppLocalizations.of(context);
    try {
      await ref
          .read(accountRepositoryProvider)
          .setArchived(account.id, !account.archived);
    } catch (_) {
      if (mounted) setState(() => _problem = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    ref.watch(accountsProvider); // keeps the list alive while it is read
    final today = ref.watch(todayProvider);
    final account = _account;
    final loading = widget.id != null && account == null;
    return SubPage(
      title: widget.id == null ? t.newAccount : t.editAccount,
      bottom: loading
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_problem case final p?) ProblemText(p),
                FilledButton(onPressed: _save, child: Text(t.save)),
              ],
            ),
      children: loading
          ? const []
          : [
              Labeled(
                t.name,
                child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(errorText: _nameError),
                ),
              ),
              if (account == null)
                Labeled(
                  t.accountKind,
                  child: Picker(
                    items: [
                      for (final k in AccountKind.values)
                        (id: k.name, name: accountKindName(k, t)),
                    ],
                    selected: _kind.name,
                    onPick: (k) =>
                        setState(() => _kind = AccountKind.values.byName(k)),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(accountKindName(account.kind, t)),
                ),
              Labeled(
                t.openingDate,
                child: DayField(
                  day: _openedOn ?? today,
                  today: today,
                  onPick: (d) => setState(() => _openedOn = d),
                ),
              ),
              Labeled(
                t.openingBalance,
                child: AmountField(
                  _opening,
                  signed: true,
                  error: _openingError,
                ),
              ),
              Text(t.openingHelp, style: Theme.of(context).textTheme.bodySmall),
              if (account != null) ...[
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => _toggleArchived(account),
                  child: Text(account.archived ? t.unarchive : t.archive),
                ),
              ],
            ],
    );
  }
}
