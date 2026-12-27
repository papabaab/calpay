import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/gateway.dart';
import '../../core/ai/quick_list.dart';
import '../../core/data/category_repository.dart';
import '../../core/data/providers.dart';
import '../../core/data/receipt_repository.dart';
import '../access/lock.dart';

/// The ID of the receipt being read, if any.
final receiptQueueProvider = NotifierProvider<ReceiptQueue, String?>(
  ReceiptQueue.new,
);

/// Reads the waiting receipts, one at a time, and only while the app is
/// unlocked and in front (architecture 6.2). Nothing works in the background.
class ReceiptQueue extends Notifier<String?> {
  static const _afterOffline = Duration(minutes: 1);

  Future<void> _last = Future.value();
  Future<AiProblem?>? _pass;
  bool _again = false;
  Timer? _timer;

  @override
  String? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  /// The lock only closes when the owner comes back, so an app out of sight has
  /// to be told apart.
  bool get _mayRead =>
      ref.mounted &&
      !ref.read(lockProvider) &&
      switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
        _ => false,
      };

  /// Reads all that waits, until something stops it. Returns what did. Asked
  /// again meanwhile, it looks once more at the end, unless it was stopped.
  Future<AiProblem?> run() {
    _again = _pass != null;
    return _pass ??= _run().whenComplete(() => _pass = null);
  }

  Future<AiProblem?> _run() async {
    AiProblem? problem;
    try {
      do {
        _again = false;
        problem = null;
        final tried = <String>{};
        while (_mayRead && problem == null) {
          final id = await ref
              .read(receiptRepositoryProvider)
              .nextQueued(tried);
          if (id == null) break;
          tried.add(id);
          problem = await read(id);
          // Only about that photo: the next one can be fine.
          if (problem == AiProblem.unusable) problem = null;
        }
      } while (_again && problem == null && _mayRead);
    } catch (_) {
      return AiProblem.unavailable; // the data could not be read or written
    }
    return problem;
  }

  /// Reads one receipt, after the one being read. The result is in the database;
  /// what is returned only says why there is none.
  Future<AiProblem?> read(String id) {
    final done = _last.then((_) => _read(id));
    _last = done.then<void>((_) {}, onError: (_) {});
    return done;
  }

  Future<AiProblem?> _read(String id) async {
    if (!_mayRead) return null;
    _timer?.cancel();
    final receipts = ref.read(receiptRepositoryProvider);
    final gateway = ref.read(aiGatewayProvider);
    final receipt = await receipts.load(id);
    if (receipt == null || receipt.status != ReceiptStatus.queued) return null;
    final categories = await ref
        .read(categoryRepositoryProvider)
        .watchAll()
        .first;
    if (!_mayRead) return null; // checked last, just before sending
    state = id;
    AiProblem? problem;
    try {
      final answer = await gateway.readReceiptPhoto(
        receipt.image,
        categoriesForAi(categories, CategoryKind.expense),
        ref.read(todayProvider),
      );
      await receipts.setReady(id, answer);
    } catch (e) {
      problem = e is AiProblem ? e : AiProblem.unavailable;
      switch (problem) {
        // Nobody read it: not an attempt.
        case AiProblem.off || AiProblem.offline || AiProblem.quota:
          break;
        case AiProblem.unusable || AiProblem.unavailable:
          await receipts.addFailure(
            id,
            unreadable: problem == AiProblem.unusable,
          );
      }
    }
    if (ref.mounted) {
      state = null;
      if (problem == AiProblem.offline) {
        _timer = Timer(_afterOffline, () => unawaited(run()));
      }
    }
    return problem;
  }
}
