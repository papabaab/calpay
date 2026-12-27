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

/// What the owner has today, one field per kind of account.
class FirstAccountsPage extends ConsumerStatefulWidget {
  const FirstAccountsPage({super.key});

  @override
  ConsumerState<FirstAccountsPage> createState() => _FirstAccountsPageState();
}

class _FirstAccountsPageState extends ConsumerState<FirstAccountsPage> {
  final _fields = {
    for (final kind in AccountKind.values) kind: TextEditingController(),
  };
  bool _checked = false;
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  static String _name(AccountKind kind, AppLocalizations t) => switch (kind) {
    AccountKind.cash => t.cashAccount,
    AccountKind.crypto => t.cryptoAccount,
    _ => accountKindName(kind, t),
  };

  bool _empty(AccountKind kind) => _fields[kind]!.text.trim().isEmpty;
  int? _balance(AccountKind kind) => parseBalance(_fields[kind]!.text);
  bool _wrong(AccountKind kind) => !_empty(kind) && _balance(kind) == null;

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final filled = AccountKind.values.where((k) => !_empty(k)).toList();
    setState(() {
      _checked = true;
      _problem = filled.isEmpty ? t.firstAccountsEmpty : null;
    });
    if (filled.isEmpty || filled.any(_wrong)) return;
    setState(() => _saving = true);
    try {
      await ref.read(accountRepositoryProvider).createFirst([
        for (final kind in filled)
          (name: _name(kind, t), kind: kind, openingBalance: _balance(kind)!),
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
    ref.read(setupProvider.notifier).accountsCreated();
    // Once the app has opened. Left without an answer, the notice comes back
    // before the first request.
    WidgetsBinding.instance.addPostFrameCallback((_) => router.push('/ai'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final total = AccountKind.values.fold(0, (s, k) => s + (_balance(k) ?? 0));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      t.firstAccountsTitle,
                      style: text.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 18),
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
                  for (final kind in AccountKind.values)
                    Labeled(
                      _name(kind, t),
                      child: AmountField(
                        _fields[kind]!,
                        signed: kind == AccountKind.bank,
                        error: _checked && _wrong(kind)
                            ? t.invalidBalance
                            : null,
                        onChanged: () => setState(() => _problem = null),
                      ),
                    ),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_problem case final p?) ProblemText(p),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(t.next),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
