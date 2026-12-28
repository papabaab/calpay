import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../core/data/entry_repository.dart' show EntryKind;
import '../core/money/period.dart';
import '../features/access/first_accounts_page.dart';
import '../features/access/welcome_page.dart';
import '../features/accounts/account_page.dart';
import '../features/accounts/accounts_page.dart';
import '../features/assistant/ai_notice_page.dart';
import '../features/assistant/assistant_page.dart';
import '../features/cashflow/cashflow_page.dart';
import '../features/categories/categories_page.dart';
import '../features/entries/entries_page.dart';
import '../features/entries/entry_form_page.dart';
import '../features/entries/quick_add_page.dart';
import '../features/entries/review_page.dart';
import '../features/plan/goal_form_page.dart';
import '../features/plan/plan_page.dart';
import '../features/plan/recurring_form_page.dart';
import '../features/receipts/crop_page.dart';
import '../features/receipts/photo.dart';
import '../features/receipts/receipts_page.dart';
import '../features/settings/settings_page.dart';
import 'shell.dart';

/// The only page that can be reached while locked.
const lockedPath = '/locked';
const homePath = '/cashflow';

/// What can be reached now. Only [open] gives access to the whole app.
enum Gate {
  welcome('/welcome'),
  firstAccounts('/start'),
  locked(lockedPath),
  open(null);

  const Gate(this.onlyPath);
  final String? onlyPath;
}

GoRouter createRouter(ValueListenable<Gate> gate) => GoRouter(
  initialLocation: lockedPath,
  refreshListenable: gate,
  redirect: (_, state) {
    final path = state.uri.path;
    if (gate.value.onlyPath case final only?) return path == only ? null : only;
    return Gate.values.any((g) => g.onlyPath == path) ? homePath : null;
  },
  routes: [
    GoRoute(
      path: Gate.welcome.onlyPath!,
      builder: (_, _) => const WelcomePage(),
    ),
    GoRoute(
      path: Gate.firstAccounts.onlyPath!,
      builder: (_, _) => const FirstAccountsPage(),
    ),
    GoRoute(path: lockedPath, builder: (_, _) => const QuickAddPage()),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(shell),
      branches: [
        _branch(homePath, (_, _) => const CashflowPage()),
        _branch('/accounts', (_, _) => const AccountsPage()),
        _branch('/plan', (_, _) => const PlanPage()),
        _branch(
          '/assistant',
          (_, s) =>
              AssistantPage(list: s.uri.queryParameters.containsKey('list')),
        ),
      ],
    ),
    GoRoute(
      path: '/add',
      builder: (_, s) => EntryFormPage(
        kind: s.uri.queryParameters['kind'] == 'transfer'
            ? EntryKind.transfer
            : EntryKind.expense,
      ),
    ),
    GoRoute(
      path: '/entry',
      builder: (_, s) => EntryFormPage(id: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/recurring',
      builder: (_, s) => RecurringFormPage(id: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/goal',
      builder: (_, s) => GoalFormPage(id: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/entries',
      builder: (_, s) {
        final q = s.uri.queryParameters;
        return EntriesPage(
          period: Period.containing(
            PeriodKind.values.byName(q['kind']!),
            Day.parse(q['day']!),
          ),
          categoryId: q['category'],
        );
      },
    ),
    GoRoute(
      path: '/account',
      builder: (_, s) => AccountPage(id: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/review',
      redirect: (_, s) => s.extra is Review ? null : homePath,
      builder: (_, s) => ReviewPage(s.extra! as Review),
    ),
    GoRoute(
      path: '/crop',
      redirect: (_, s) => s.extra is PagePhoto ? null : homePath,
      builder: (_, s) => CropPage((s.extra! as PagePhoto).jpeg),
    ),
    GoRoute(
      path: '/receipt',
      builder: (_, s) => EntryFormPage(receiptId: s.uri.queryParameters['id']),
    ),
    GoRoute(path: '/receipts', builder: (_, _) => const ReceiptsPage()),
    GoRoute(path: '/ai', builder: (_, _) => const AiNoticePage()),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
    GoRoute(path: '/categories', builder: (_, _) => const CategoriesPage()),
  ],
);

StatefulShellBranch _branch(String path, GoRouterWidgetBuilder builder) =>
    StatefulShellBranch(
      routes: [GoRoute(path: path, builder: builder)],
    );
