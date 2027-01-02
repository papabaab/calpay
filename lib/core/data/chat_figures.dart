/// What the assistant may read during a chat (architecture 5.2). Five functions
/// that only read, and only totals: never an entry, a note or a shop.
library;

import '../money/period.dart';
import 'account_repository.dart';
import 'budget_repository.dart';
import 'category_repository.dart';
import 'entry_repository.dart';
import 'goal_repository.dart';

enum ChatFunction {
  getCashflow,
  getCategoryTotals,
  getAccountBalances,
  getBudgetStatus,
  getGoalProgress,
}

/// A request that was checked. [category] is the name of one that exists.
typedef ChatCall = ({ChatFunction function, Period? period, String? category});

/// The figures of one call. What is sent to the AI ([toJson]) and what the owner
/// sees beside the answer come from the same object.
sealed class ChatResult {
  const ChatResult();
  Map<String, Object?> toJson(Day today);
}

class CashflowResult extends ChatResult {
  const CashflowResult(this.period, this.moneyIn, this.moneyOut);
  final Period period;
  final int moneyIn;
  final int moneyOut;
  int get net => moneyIn - moneyOut;

  @override
  Map<String, Object?> toJson(Day today) => {
    ..._dates(period, today),
    'in': moneyIn,
    'out': moneyOut,
    'net': net,
  };
}

class CategoriesResult extends ChatResult {
  const CategoriesResult(this.period, this.totals);
  final Period period;
  final List<CategoryTotal> totals;

  @override
  Map<String, Object?> toJson(Day today) => {
    ..._dates(period, today),
    'categories': [
      for (final c in totals)
        {'name': c.name, 'kind': c.kind.name, 'total': c.amount},
    ],
  };
}

class BalancesResult extends ChatResult {
  const BalancesResult(this.accounts, this.setAside);
  final List<AccountInfo> accounts;

  /// Money put toward goals.
  final int setAside;
  int get total => accounts.fold(0, (sum, a) => sum + a.balance);
  int get available => total - setAside;

  @override
  Map<String, Object?> toJson(Day today) => {
    'accountsToday': [
      for (final a in accounts) {'name': a.name, 'balance': a.balance},
    ],
    'totalOfAccounts': total,
    'setAsideForGoals': setAside,
    'available': available,
  };
}

class BudgetsResult extends ChatResult {
  const BudgetsResult(this.month, this.budgets);
  final Period month;
  final List<BudgetStatus> budgets;

  @override
  Map<String, Object?> toJson(Day today) => {
    'budgets': [
      for (final b in budgets)
        {
          'category': b.name,
          ..._dates(b.period, today),
          'limit': b.limit,
          'used': b.spent,
          'left': b.left,
        },
    ],
  };
}

class GoalsResult extends ChatResult {
  const GoalsResult(this.goals);
  final List<Goal> goals;

  @override
  Map<String, Object?> toJson(Day today) => {
    'goals': [
      for (final g in goals)
        {
          'name': g.name,
          'target': g.target,
          'setAside': g.saved,
          'left': g.left,
          'targetDate': g.date.iso,
          'toSetAsideEachMonth': g.monthly(today),
        },
    ],
  };
}

Map<String, Object?> _dates(Period p, Day today) => {
  'period': p.kind.name,
  'from': p.first.iso,
  // Today when it is not over, or the AI would speak of days to come.
  'to': p.contains(today) ? today.iso : p.last.iso,
};

class ChatFigures {
  ChatFigures({
    required this._entries,
    required this._accounts,
    required this._categories,
    required this._budgets,
    required this._goals,
  });
  final EntryRepository _entries;
  final AccountRepository _accounts;
  final CategoryRepository _categories;
  final BudgetRepository _budgets;
  final GoalRepository _goals;

  Future<ChatResult> read(ChatCall call) async {
    final (:function, :period, :category) = call;
    switch (function) {
      case ChatFunction.getCashflow:
        final days = await _entries.watchDays(period!).first;
        return CashflowResult(
          period,
          days.fold(0, (sum, d) => sum + d.moneyIn),
          days.fold(0, (sum, d) => sum + d.moneyOut),
        );
      case ChatFunction.getCategoryTotals:
        final totals = await _entries.watchCategoryTotals(period!).first;
        if (category == null) return CategoriesResult(period, totals);
        // Nothing spent is a zero, not a missing category. An expense and an
        // income category can share a name: both are given.
        final amounts = {for (final c in totals) c.id: c.amount};
        return CategoriesResult(period, [
          for (final c in await _categories.watchAll().first)
            if (c.name == category)
              (
                id: c.id,
                name: c.name,
                kind: c.kind,
                amount: amounts[c.id] ?? 0,
              ),
        ]);
      case ChatFunction.getAccountBalances:
        final all = await _accounts.watchAll().first;
        final goals = await _goals.watchAll().first;
        return BalancesResult(
          // Archived accounts count too, as on the accounts page.
          [
            for (final a in all)
              if (!a.archived || a.balance != 0) a,
          ],
          goals.fold(0, (sum, g) => sum + g.saved),
        );
      case ChatFunction.getBudgetStatus:
        final all = await _budgets.watchIn(period!).first;
        return BudgetsResult(period, [
          for (final b in all)
            if (b.limit > 0 && (category == null || b.name == category)) b,
        ]);
      case ChatFunction.getGoalProgress:
        return GoalsResult(await _goals.watchAll().first);
    }
  }
}
