import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/widgets.dart';
import '../../core/ai/gateway.dart';
import '../../core/ai/quick_list.dart';
import '../../core/data/entry_repository.dart' show CategoryKind, EntrySource;
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../entries/review_page.dart';
import 'chat_view.dart';

/// What to tell the owner when the AI fails. Everything else still works.
String aiProblemText(AiProblem p, AppLocalizations t) => switch (p) {
  AiProblem.off => t.aiOff,
  AiProblem.offline => t.aiOffline,
  AiProblem.quota => t.aiQuota,
  AiProblem.unusable => t.aiUnusable,
  AiProblem.unavailable => t.aiUnavailable,
};

/// The names the AI may choose from for an entry, once they are loaded.
Choices? aiChoices(WidgetRef ref) {
  // The account used last comes first. Crypto and archived ones are left out.
  final accounts = ref.watch(accountNamesProvider).value;
  final categories = ref.watch(categoriesProvider).value;
  return accounts == null || categories == null
      ? null
      : (
          accounts: accounts,
          expense: categoriesForAi(categories, CategoryKind.expense),
          income: categoriesForAi(categories, CategoryKind.income),
        );
}

/// Two sides: a chat, and the quick list when [list].
class AssistantPage extends ConsumerWidget {
  const AssistantPage({super.key, this.list = false});
  final bool list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final agreed = ref.watch(aiAgreedProvider);
    if (agreed.value ?? false) {
      final sides = Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Segments(
          label: t.chatSide,
          items: [
            (id: '/assistant', name: t.chatQuestion),
            (id: '/assistant?list', name: t.quickList),
          ],
          selected: list ? '/assistant?list' : '/assistant',
          onPick: context.go,
        ),
      );
      // Both stay alive: what was typed is still there on the way back.
      return IndexedStack(
        index: list ? 1 : 0,
        children: [
          ChatView(sides: sides),
          TabPage(title: t.navAssistant, children: [sides, const _QuickList()]),
        ],
      );
    }
    return TabPage(
      title: t.navAssistant,
      children: switch (agreed) {
        AsyncData() => [
          Text(t.aiOff),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => context.push('/ai'),
            child: Text(t.aiTurnOn, textAlign: TextAlign.center),
          ),
        ],
        AsyncError() => [
          LoadFailed(onRetry: () => ref.invalidate(aiAgreedProvider)),
        ],
        _ => const [],
      },
    );
  }
}

/// A text that the AI turns into entries to review. It stays in the field until
/// they are saved.
class _QuickList extends ConsumerStatefulWidget {
  const _QuickList();

  @override
  ConsumerState<_QuickList> createState() => _QuickListState();
}

class _QuickListState extends ConsumerState<_QuickList> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _problem;
  String? _detail;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(Choices choices) async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final text = _text.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _problem = null;
      _detail = null;
    });
    var proposals = const <Proposal>[];
    String? problem;
    String? detail;
    try {
      proposals = await ref
          .read(aiGatewayProvider)
          .readList(text, choices, ref.read(todayProvider));
      if (proposals.isEmpty) problem = t.listNothing;
    } catch (e) {
      final p = e is AiProblem ? e : AiProblem.unavailable;
      problem = aiProblemText(p, t);
      if (p == AiProblem.unavailable) detail = lastAiError;
    }
    // Locked in the meantime: the review must not open over the locked page.
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
      _detail = detail;
    });
    if (problem != null) return;
    final Review review = (
      source: EntrySource.quickList,
      text: text,
      proposals: proposals,
    );
    final saved = await context.push<bool>('/review', extra: review);
    if ((saved ?? false) && mounted) setState(_text.clear);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final choices = aiChoices(ref);
    final accounts = choices?.accounts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.listIntro),
        const SizedBox(height: 18),
        Labeled(
          t.listLabel,
          child: TextField(
            controller: _text,
            minLines: 3,
            maxLines: 8,
            maxLength: 1000,
            readOnly: _busy,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: t.listExample,
              hintMaxLines: 3,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (accounts != null && accounts.isEmpty) ProblemText(t.noAccounts),
        FilledButton(
          onPressed:
              _busy ||
                  choices == null ||
                  choices.accounts.isEmpty ||
                  _text.text.trim().isEmpty
              ? null
              : () => _send(choices),
          child: Text(
            _busy ? t.listSending : t.listSend,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 10),
        if (_problem case final p?) ProblemText(p),
        if (_detail case final d?)
          Text(d, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
