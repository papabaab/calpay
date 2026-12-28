import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/widgets.dart';
import '../../core/ai/gateway.dart';
import '../../core/data/providers.dart';
import '../../core/data/receipt_repository.dart';
import '../../core/money/format.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../assistant/assistant_page.dart' show aiProblemText;
import 'queue.dart';

/// The receipts that wait for the AI, or for the owner. Opening it reads those
/// that wait. Photos are not shown here: they are read one at a time.
class ReceiptsPage extends ConsumerStatefulWidget {
  const ReceiptsPage({super.key});

  @override
  ConsumerState<ReceiptsPage> createState() => _ReceiptsPageState();
}

class _ReceiptsPageState extends ConsumerState<ReceiptsPage> {
  bool _busy = false;
  AiProblem? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run({bool failedToo = false}) async {
    if (!mounted) return;
    final queue = ref.read(receiptQueueProvider.notifier);
    setState(() {
      _busy = true;
      _problem = null;
    });
    AiProblem? problem;
    try {
      if (failedToo) await ref.read(receiptRepositoryProvider).retry();
      problem = await queue.run();
    } catch (_) {
      problem = AiProblem.unavailable;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final receipts = ref.watch(openReceiptsProvider);
    final reading = ref.watch(receiptQueueProvider);
    final all = receipts.value ?? const <OpenReceipt>[];
    final ai = ref.watch(aiAvailableProvider);
    final unread = ai && all.any((r) => r.status != ReceiptStatus.ready);

    String about(OpenReceipt r) {
      final day = formatShortDay(Day.of(r.takenAt.toLocal()), t.localeName);
      return switch (r.typed) {
        final amount? => t.receiptTakenTyped(
          day,
          formatFcfa(amount, t.localeName),
        ),
        null => t.receiptTaken(day),
      };
    }

    return SubPage(
      title: t.openReceiptsTitle,
      bottom: !unread
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_problem case final p?)
                  ProblemText(
                    p == AiProblem.offline
                        ? t.receiptOffline
                        : aiProblemText(p, t),
                  ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _run(failedToo: true),
                  child: Text(t.retry),
                ),
              ],
            ),
      children: [
        if (receipts.hasError)
          LoadFailed(onRetry: () => ref.invalidate(openReceiptsProvider))
        else if (receipts.hasValue) ...[
          Text(
            all.isEmpty
                ? t.noOpenReceipts
                : ai
                ? t.openReceiptsHelp
                : t.openReceiptsFill,
          ),
          const SizedBox(height: 8),
          for (final r in all)
            RowLink(
              key: ValueKey(r.id),
              switch (r.status) {
                _ when !ai => t.receiptToFill,
                _ when r.id == reading => t.receiptBeingRead,
                ReceiptStatus.ready => t.receiptReady,
                ReceiptStatus.failed => t.receiptFailed,
                _ => t.receiptQueued,
              },
              subtitle: about(r),
              onTap: () => unawaited(context.push('/receipt?id=${r.id}')),
            ),
        ],
      ],
    );
  }
}
