import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/data/providers.dart';
import '../l10n/app_localizations.dart';
import 'theme.dart';
import 'widgets.dart';

/// Bottom bar: Cashflow, Comptes, +, Prévoir, Assistant.
class AppShell extends ConsumerWidget {
  const AppShell(this.shell, {super.key});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final waiting = ref.watch(pendingProvider).value?.length ?? 0;
    Widget tab(int index, IconData icon, String label, {int badge = 0}) =>
        Expanded(
          child: _Tab(
            icon: icon,
            badge: badge,
            label: label,
            selected: shell.currentIndex == index,
            onTap: () => shell.goBranch(
              index,
              initialLocation: index == shell.currentIndex,
            ),
          ),
        );
    return Scaffold(
      body: SafeArea(bottom: false, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                tab(0, Icons.bar_chart_rounded, t.navCashflow),
                tab(1, Icons.account_balance_wallet_outlined, t.navAccounts),
                Expanded(
                  child: Center(
                    heightFactor: 1,
                    child: IconButton.filled(
                      onPressed: () => context.push('/add'),
                      tooltip: t.addEntry,
                      icon: const Icon(Icons.add, size: 28),
                      style: IconButton.styleFrom(
                        fixedSize: const Size.square(56),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                ),
                tab(2, Icons.adjust_rounded, t.navPlan, badge: waiting),
                tab(3, Icons.chat_bubble_outline_rounded, t.navAssistant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.badge,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;

  /// How many items wait there.
  final int badge;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : AppColors.muted;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge.count(
                  count: badge,
                  isLabelVisible: badge > 0,
                  backgroundColor: AppColors.ink,
                  textColor: Colors.white,
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 3),
                // Shrinks instead of wrapping when the phone uses large text.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    // Capped so that all tabs keep the same size.
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.15),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Title and content of a tab.
class TabPage extends StatelessWidget {
  const TabPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
    children: [
      PageHeader(title, trailing: trailing),
      const SizedBox(height: 16),
      ...children,
    ],
  );
}
