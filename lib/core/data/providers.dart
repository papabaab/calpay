import 'dart:io';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/gateway.dart';
import '../db/database.dart';
import '../money/period.dart';
import 'account_repository.dart';
import 'budget_repository.dart';
import 'category_repository.dart';
import 'chat_figures.dart';
import 'entry_repository.dart';
import 'goal_repository.dart';
import 'owner_repository.dart';
import 'receipt_repository.dart';
import 'recurring_repository.dart';

/// Set once at start, when the encrypted database is open.
final databaseProvider = Provider<AppDatabase>(
  (_) => throw StateError('The database is not open yet'),
);

/// Replaced in tests.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final entryRepositoryProvider = Provider(
  (ref) => EntryRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final accountRepositoryProvider = Provider(
  (ref) => AccountRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final categoryRepositoryProvider = Provider(
  (ref) => CategoryRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final budgetRepositoryProvider = Provider(
  (ref) => BudgetRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final goalRepositoryProvider = Provider(
  (ref) => GoalRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final recurringRepositoryProvider = Provider(
  (ref) => RecurringRepository(
    ref.watch(databaseProvider),
    ref.watch(entryRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

final receiptRepositoryProvider = Provider(
  (ref) => ReceiptRepository(ref.watch(databaseProvider)),
);

final chatFiguresProvider = Provider(
  (ref) => ChatFigures(
    entries: ref.watch(entryRepositoryProvider),
    accounts: ref.watch(accountRepositoryProvider),
    categories: ref.watch(categoryRepositoryProvider),
    budgets: ref.watch(budgetRepositoryProvider),
    goals: ref.watch(goalRepositoryProvider),
  ),
);

final ownerRepositoryProvider = Provider(
  (ref) => OwnerRepository(ref.watch(databaseProvider)),
);

/// Not on iPhone yet: the AI needs a Firebase app for it, or a model on the
/// phone. Nothing about it is shown there.
final aiAvailableProvider = Provider((_) => !Platform.isIOS);

/// Replaced in tests.
final aiSendProvider = Provider<AiSend>((_) => sendToGoogle);

final aiGatewayProvider = Provider(
  (ref) => AiGateway(
    agreed: ref.watch(ownerRepositoryProvider).aiAgreed,
    send: ref.watch(aiSendProvider),
  ),
);

final aiAgreedProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(ownerRepositoryProvider).watchAi(),
);

/// Refreshed when the app comes back to the front, in case the day changed.
final todayProvider = Provider((ref) => Day.of(ref.watch(clockProvider)()));

// autoDispose: figures leave the memory with their screen, so also on lock.

final daysProvider = StreamProvider.autoDispose.family<List<DayFlow>, Period>(
  (ref, period) => ref.watch(entryRepositoryProvider).watchDays(period),
);

final categoryTotalsProvider = StreamProvider.autoDispose
    .family<List<CategoryTotal>, Period>(
      (ref, period) =>
          ref.watch(entryRepositoryProvider).watchCategoryTotals(period),
    );

final receiptPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>(
      (ref, entryId) => ref.watch(receiptRepositoryProvider).photoOf(entryId),
    );

/// Receipts still to be read or checked.
final openReceiptsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(receiptRepositoryProvider).watchOpen(),
);

typedef LinesQuery = ({Period period, String? categoryId, int limit});

final linesProvider = StreamProvider.autoDispose
    .family<List<EntryLine>, LinesQuery>(
      (ref, q) => ref
          .watch(entryRepositoryProvider)
          .watchLines(q.period, categoryId: q.categoryId, limit: q.limit),
    );

final accountsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(accountRepositoryProvider).watchAll(),
);

final categoriesProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(categoryRepositoryProvider).watchAll(),
);

/// The budgets of the current month.
final budgetsProvider = StreamProvider.autoDispose(
  (ref) =>
      ref.watch(budgetRepositoryProvider).watchMonth(ref.watch(todayProvider)),
);

final budgetAlertsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(budgetRepositoryProvider).watchAlerts(),
);

final goalsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(goalRepositoryProvider).watchAll(),
);

final rulesProvider = StreamProvider.autoDispose(
  (ref) => ref
      .watch(recurringRepositoryProvider)
      .watchRules(ref.watch(todayProvider)),
);

final dueDaysProvider = StreamProvider.autoDispose(
  (ref) => ref
      .watch(recurringRepositoryProvider)
      .watchDueDays(ref.watch(todayProvider)),
);

final pendingProvider = StreamProvider.autoDispose(
  (ref) => ref
      .watch(recurringRepositoryProvider)
      .watchPending(ref.watch(todayProvider)),
);

final backupDatesProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(ownerRepositoryProvider).watchBackup(),
);

// Names only, for quick add.

final accountNamesProvider = StreamProvider(
  (ref) => ref.watch(entryRepositoryProvider).watchAccountNames(),
);

final expenseCategoryNamesProvider = StreamProvider(
  (ref) => ref.watch(entryRepositoryProvider).watchExpenseCategoryNames(),
);
