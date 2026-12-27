import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/account_repository.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/money.dart';
import '../../l10n/app_localizations.dart';

String accountKindName(AccountKind kind, AppLocalizations t) => switch (kind) {
  AccountKind.cash => t.kindCash,
  AccountKind.mobileMoney => t.kindMobileMoney,
  AccountKind.bank => t.kindBank,
  AccountKind.crypto => t.kindCrypto,
};

class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final accounts = ref.watch(accountsProvider);
    final goals = ref.watch(goalsProvider);
    return TabPage(
      title: t.navAccounts,
      // Both or nothing: without the goals, too much would look available.
      children: switch ((accounts, goals)) {
        (AsyncData(value: final all), AsyncData(value: final goals)) =>
          _content(context, all, goals.fold(0, (sum, g) => sum + g.saved)),
        (AsyncError(), _) || (_, AsyncError()) => [
          LoadFailed(
            onRetry: () => ref
              ..invalidate(accountsProvider)
              ..invalidate(goalsProvider),
          ),
        ],
        _ => const [],
      },
    );
  }

  List<Widget> _content(
    BuildContext context,
    List<AccountInfo> all,
    int setAside,
  ) {
    final t = AppLocalizations.of(context);
    final archived = all.where((a) => a.archived).toList();
    final open = all.where((a) => !a.archived).toList();
    return [
      if (all.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(t.noAccounts),
        )
      else
        // Archived accounts count too: their money still exists.
        _Summary(
          total: all.fold(0, (sum, a) => sum + a.balance),
          setAside: setAside,
        ),
      const SizedBox(height: 8),
      for (final a in open) _AccountRow(a),
      const SizedBox(height: 18),
      if (open.length > 1) ...[
        OutlinedButton.icon(
          onPressed: () => context.push('/add?kind=transfer'),
          icon: const Icon(Icons.swap_vert_rounded),
          label: Text(t.transferBetween, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 10),
      ],
      for (final a in open.where((a) => a.kind == AccountKind.crypto)) ...[
        OutlinedButton(
          onPressed: () => showSheet<void>(context, (_) => _ValueSheet(a)),
          child: Text(t.updateValueOf(a.name), textAlign: TextAlign.center),
        ),
        const SizedBox(height: 10),
      ],
      OutlinedButton.icon(
        onPressed: () => context.push('/account'),
        icon: const Icon(Icons.add_rounded),
        label: Text(t.newAccount, textAlign: TextAlign.center),
      ),
      if (archived.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text(t.archivedSection, style: Theme.of(context).textTheme.titleMedium),
        for (final a in archived) _AccountRow(a),
      ],
    ];
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.total, required this.setAside});
  final int total;

  /// Money put toward goals.
  final int setAside;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: AppColors.ink);
    Widget part(String label, int amount) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: small),
          HideableAmount(formatNumber(amount, t.localeName), text.titleSmall),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(24),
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
                      Text(t.available, style: text.labelLarge),
                      HideableAmount(
                        formatFcfa(total - setAside, t.localeName),
                        text.headlineLarge?.copyWith(fontSize: 40),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const AmountsEye(),
            ],
          ),
          const Divider(color: AppColors.ink, thickness: 1.5, height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: part(t.accountsTotal, total)),
              const SizedBox(width: 12),
              Expanded(child: part(t.setAside, setAside)),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(this.account);
  final AccountInfo account;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: InkWell(
        onTap: () => context.push('/account?id=${account.id}'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.name, style: text.titleSmall),
                    Text(
                      accountKindName(account.kind, t),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: HideableAmount(
                    formatNumber(account.balance, t.localeName),
                    text.titleMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Current value of a crypto account, typed by hand.
class _ValueSheet extends ConsumerStatefulWidget {
  const _ValueSheet(this.account);
  final AccountInfo account;

  @override
  ConsumerState<_ValueSheet> createState() => _ValueSheetState();
}

class _ValueSheetState extends ConsumerState<_ValueSheet> {
  final _value = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final value = parseBalance(_value.text);
    if (value == null || value < 0) {
      setState(() => _error = t.invalidBalance);
      return;
    }
    try {
      await ref
          .read(entryRepositoryProvider)
          .setValue(widget.account.id, value);
    } catch (_) {
      if (mounted) setState(() => _error = t.saveProblem);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SheetBody(
      title: widget.account.name,
      actions: [
        FilledButton(onPressed: _save, child: Text(t.update)),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [
        Labeled(
          t.currentValue,
          child: AmountField(_value, error: _error, autofocus: true),
        ),
        Text(t.valueHelp, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
