import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../l10n/app_localizations.dart';
import '../accounts/accounts_page.dart' show accountKindName;
import '../backup/backup_section.dart';
import 'setup.dart';

typedef _First = ({
  String name,
  AccountKind kind,
  TextEditingController balance,
});

/// What the owner has today. The usual accounts are proposed: the owner removes
/// those that do not exist and adds the missing ones.
class FirstAccountsPage extends ConsumerStatefulWidget {
  const FirstAccountsPage({super.key});

  @override
  ConsumerState<FirstAccountsPage> createState() => _FirstAccountsPageState();
}

class _FirstAccountsPageState extends ConsumerState<FirstAccountsPage> {
  /// Null until the language is known.
  List<_First>? _proposed;
  List<_First> get _accounts => _proposed!;
  bool _checked = false;
  bool _saving = false;
  String? _problem;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = AppLocalizations.of(context);
    _proposed ??= [
      _first(t.cashAccount, AccountKind.cash),
      _first('Orange Money', AccountKind.mobileMoney),
      _first('Wave', AccountKind.mobileMoney),
      _first(t.bankAccount, AccountKind.bank),
    ];
  }

  @override
  void dispose() {
    for (final account in _accounts) {
      account.balance.dispose();
    }
    super.dispose();
  }

  static _First _first(String name, AccountKind kind) =>
      (name: name, kind: kind, balance: TextEditingController());

  /// Nothing typed is 0: an account left in the list is never dropped silently.
  static int? _balance(_First a) =>
      a.balance.text.trim().isEmpty ? 0 : parseBalance(a.balance.text);

  Future<void> _add() async {
    final added = await showSheet<({String name, AccountKind kind})>(
      context,
      (_) => const _AddAccountSheet(),
    );
    if (added == null || !mounted) return;
    setState(() {
      _problem = null;
      _accounts.add(_first(added.name, added.kind));
    });
  }

  void _remove(_First account) {
    setState(() {
      _problem = null;
      _accounts.remove(account);
    });
    // Its field still uses it until the next frame.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => account.balance.dispose(),
    );
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    setState(() {
      _checked = true;
      _problem = _accounts.isEmpty ? t.firstAccountsEmpty : null;
    });
    if (_accounts.isEmpty || _accounts.any((a) => _balance(a) == null)) return;
    setState(() => _saving = true);
    try {
      await ref.read(accountRepositoryProvider).createFirst([
        for (final a in _accounts)
          (name: a.name, kind: a.kind, openingBalance: _balance(a)!),
      ]);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = t.saveProblem;
      });
      return;
    }
    if (!mounted) return;
    final router = GoRouter.of(context);
    final ai = ref.read(aiAvailableProvider);
    ref.read(setupProvider.notifier).accountsCreated();
    if (!ai) return;
    // Once the app has opened. Left without an answer, the notice comes back
    // before the first request.
    WidgetsBinding.instance.addPostFrameCallback((_) => router.push('/ai'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final total = _accounts.fold(0, (s, a) => s + (_balance(a) ?? 0));
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          // The settings open once the app has accounts.
          header: PageHeader(t.firstAccountsTitle, settings: false),
          bottom: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_problem case final p?) ProblemText(p),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(t.next),
              ),
            ],
          ),
          child: ListView(
            padding: PageFrame.padding,
            children: [
              Text(t.firstAccountsHelp),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _saving
                      ? null
                      : () => restoreBackup(context, ref, replaces: false),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(
                    t.restoreInstead,
                    style: const TextStyle(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final a in _accounts)
                Padding(
                  key: ObjectKey(a.balance),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(a.name, style: text.labelLarge),
                            ),
                          ),
                          IconButton(
                            tooltip: t.removeAccount(a.name),
                            onPressed: _saving ? null : () => _remove(a),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      AmountField(
                        a.balance,
                        semanticLabel: a.name,
                        signed: a.kind == AccountKind.bank,
                        error: _checked && _balance(a) == null
                            ? t.invalidBalance
                            : null,
                        onChanged: () => setState(() => _problem = null),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saving ? null : _add,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t.addAccount),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(color: AppColors.ink, thickness: 1.5),
              const SizedBox(height: 6),
              MergeSemantics(
                child: Row(
                  children: [
                    Text(t.total, style: text.titleMedium),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OneLine(
                          formatFcfa(total, t.localeName),
                          text.titleMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gives back the name and the kind. The balance is typed in the list.
class _AddAccountSheet extends StatefulWidget {
  const _AddAccountSheet();

  @override
  State<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends State<_AddAccountSheet> {
  final _name = TextEditingController();
  AccountKind _kind = AccountKind.mobileMoney;
  bool _wrong = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty || name.length > 60) return setState(() => _wrong = true);
    Navigator.pop(context, (name: name, kind: _kind));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SheetBody(
      title: t.newAccount,
      actions: [
        FilledButton(onPressed: _add, child: Text(t.addTitle)),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(
          t.name,
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              errorText: _wrong ? t.invalidName : null,
            ),
          ),
        ),
        Labeled(
          t.accountKind,
          child: Picker(
            items: [
              for (final k in AccountKind.values)
                (id: k.name, name: accountKindName(k, t)),
            ],
            selected: _kind.name,
            onPick: (k) => setState(() => _kind = AccountKind.values.byName(k)),
          ),
        ),
      ],
    );
  }
}
