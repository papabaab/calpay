import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/ai/chat.dart';
import '../../core/ai/gateway.dart';
import '../../core/ai/quick_list.dart';
import '../../core/data/chat_figures.dart';
import '../../core/data/entry_repository.dart'
    show CategoryKind, EntryKind, EntrySource;
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../l10n/app_localizations.dart';
import '../entries/review_page.dart';
import '../plan/goals.dart' show goalAdvice;
import 'assistant_page.dart' show aiChoices, aiProblemText;

/// Questions and answers, with the app's own figures under each answer.
///
/// The conversation is only here: it goes with the page, so also on lock.
class ChatView extends ConsumerStatefulWidget {
  const ChatView({super.key, required this.sides});

  /// The choice between the chat and the quick list.
  final Widget sides;

  @override
  ConsumerState<ChatView> createState() => _ChatViewState();
}

/// A message with its answer, and what goes under it.
class _Turn {
  _Turn(this.said, {this.results = const [], this.proposals = const []});
  final ChatTurn said;
  final List<ChatResult> results;

  /// Entries to review, as long as they are not [saved].
  final List<Proposal> proposals;
  bool saved = false;
}

class _ChatViewState extends ConsumerState<ChatView> {
  final _text = TextEditingController();
  final _last = GlobalKey();
  final _turns = <_Turn>[];
  bool _reviewing = false;

  /// The question being answered.
  String? _asked;
  String? _problem;
  String? _detail;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(
    String question,
    Set<String> categories,
    Choices choices,
  ) async {
    if (_asked != null) return;
    final t = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _asked = question;
      _problem = null;
      _detail = null;
      _text.clear();
    });
    _showLast();
    _Turn? turn;
    String? problem;
    String? detail;
    try {
      final ai = ref.read(aiGatewayProvider);
      final figures = ref.read(chatFiguresProvider);
      final today = ref.read(todayProvider);
      // Like the figures under it, whatever the language of the question.
      final language = t.localeName == 'fr' ? 'French' : 'English';
      final plan = await ai.planChat(
        question,
        [for (final turn in _turns) turn.said],
        categories,
        today,
        language,
      );
      // Locked in the meantime: nothing more is read or sent.
      if (!mounted) return;
      var proposals = const <Proposal>[];
      if (plan.entries) {
        if (choices.accounts.isEmpty) {
          problem = t.noAccounts;
        } else {
          proposals = await ai.readList(question, choices, today);
          if (proposals.isEmpty) problem = t.listNothing;
        }
        if (!mounted) return;
      }
      final results = [for (final call in plan.calls) await figures.read(call)];
      if (!mounted) return;
      final answer = switch (plan.refusal) {
        ChatRefusal.investment => t.chatNoAdvice,
        ChatRefusal.change => t.chatNoChange,
        null when plan.entries => _prepared(proposals, t),
        null when plan.calls.isEmpty => plan.text,
        null => await ai.wordChat(
          question,
          plan.calls,
          results,
          today,
          language,
        ),
      };
      if (problem == null) {
        turn = _Turn(
          (
            question: question,
            calls: plan.calls,
            entries: plan.entries,
            answer: answer,
          ),
          results: results,
          proposals: proposals,
        );
      }
    } catch (e) {
      final p = e is AiProblem ? e : AiProblem.unavailable;
      problem = p == AiProblem.unusable
          ? t
                .chatUnusable // the same question would get the same answer
          : aiProblemText(p, t);
      if (p == AiProblem.unavailable) detail = lastAiError;
    }
    if (!mounted) return;
    setState(() {
      _asked = null;
      if (turn != null) {
        _turns.add(turn);
      } else if (_text.text.isEmpty) {
        _text.text = question; // to send again
      }
      _problem = problem;
      _detail = detail;
    });
    _showLast();
  }

  /// Nothing is saved without this page. Once saved, the entries cannot be
  /// opened again, or they would be saved twice.
  Future<void> _review(_Turn turn) async {
    if (_reviewing) return;
    _reviewing = true;
    final Review review = (
      source: EntrySource.chat,
      text: turn.said.question,
      proposals: turn.proposals,
    );
    final saved = await context.push<bool>('/review', extra: review);
    _reviewing = false;
    if ((saved ?? false) && mounted) setState(() => turn.saved = true);
  }

  /// From the question on: a long answer is read from its start.
  void _showLast() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final last = _last.currentContext;
    if (last != null && last.mounted) Scrollable.ensureVisible(last);
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final all = ref.watch(categoriesProvider).value;
    final categories = all == null ? null : {for (final c in all) c.name};
    final choices = aiChoices(ref);
    final typed = _text.text.trim();
    void Function()? ask(String question) =>
        _asked != null ||
            categories == null ||
            choices == null ||
            question.isEmpty
        ? null
        : () => _send(question, categories, choices);
    // Where to scroll: the last question, or the problem that stopped it.
    final lastTurn = _asked == null && _problem == null
        ? _turns.length - 1
        : -1;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(t.navAssistant),
                const SizedBox(height: 16),
                widget.sides,
                if (_turns.isEmpty && _asked == null) ...[
                  Text(t.chatIntro),
                  const SizedBox(height: 10),
                  Text(t.chatSent, style: small),
                  const SizedBox(height: 18),
                  for (final example in [
                    t.chatExampleSpent,
                    t.chatExampleBudgets,
                    t.chatExampleGoals,
                  ]) ...[
                    OutlinedButton(
                      onPressed: ask(example),
                      child: Text(example, textAlign: TextAlign.center),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                for (final (i, turn) in _turns.indexed) ...[
                  _Question(
                    turn.said.question,
                    key: i == lastTurn ? _last : ValueKey(i),
                  ),
                  Semantics(
                    liveRegion: i == lastTurn,
                    child: Text(
                      _unbroken(turn.saved ? t.chatSaved : turn.said.answer),
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final r in turn.results) _Figures(r),
                  if (turn.proposals.isNotEmpty && !turn.saved)
                    FilledButton(
                      onPressed: () => _review(turn),
                      child: Text(
                        t.chatReview(turn.proposals.length),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: 14),
                ],
                if (_asked case final question?) ...[
                  _Question(question, key: _last),
                  Semantics(
                    liveRegion: true,
                    child: Text(t.chatSending, style: small),
                  ),
                ],
                if (_problem case final p?) ProblemText(p, key: _last),
                if (_detail case final d?) Text(d, style: small),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Semantics(
                  label: t.chatField,
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      // Already said by the label.
                      hint: ExcludeSemantics(
                        child: Text(
                          t.chatField,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: ask(typed),
                tooltip: t.chatSend,
                icon: const Icon(Icons.arrow_upward_rounded),
                style: IconButton.styleFrom(fixedSize: const Size.square(50)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The total only when it is sure, as on the review page.
String _prepared(List<Proposal> all, AppLocalizations t) {
  final kinds = {for (final p in all) p.kind};
  final sure =
      kinds.length == 1 &&
      kinds.first is EntryKind &&
      all.every((p) => p.amount != null);
  return sure
      ? t.chatPreparedTotal(
          all.length,
          formatFcfa(all.fold(0, (sum, p) => sum + p.amount!), t.localeName),
        )
      : t.chatPrepared(all.length);
}

/// Amounts written by the AI must not break across lines either.
String _unbroken(String text) =>
    text.replaceAll(RegExp(r'(?<=\d)[ \u202f](?=\d{3}(?!\d)|FCFA)'), '\u00a0');

class _Question extends StatelessWidget {
  const _Question(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 280),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: const BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(6),
        ),
      ),
      child: Text(text),
    ),
  );
}

typedef _Row = ({String name, String? detail, String figure});

/// The figures of the app, straight from the database. When the AI misquotes
/// one, the owner sees it.
class _Figures extends ConsumerWidget {
  const _Figures(this.result);
  final ChatResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    String number(int n) => formatNumber(n, t.localeName);
    final (String what, List<_Row> rows, String nothing) = switch (result) {
      CashflowResult(
        :final period,
        :final moneyIn,
        :final moneyOut,
        :final net,
      ) =>
        (
          formatPeriod(period, t.localeName),
          [
            (name: t.moneyIn, detail: null, figure: number(moneyIn)),
            (name: t.moneyOut, detail: null, figure: number(moneyOut)),
            (
              name: t.chatNet,
              detail: null,
              figure: formatSigned(net, t.localeName),
            ),
          ],
          '',
        ),
      CategoriesResult(:final period, :final totals) => (
        formatPeriod(period, t.localeName),
        [
          for (final c in totals)
            (
              name: c.name,
              detail: c.kind == CategoryKind.income ? t.income : null,
              figure: number(c.amount),
            ),
        ],
        t.nothingInPeriod,
      ),
      BalancesResult(
        :final accounts,
        :final total,
        :final setAside,
        :final available,
      ) =>
        (
          t.chatToday,
          [
            for (final a in accounts)
              (name: a.name, detail: null, figure: number(a.balance)),
            (name: t.accountsTotal, detail: null, figure: number(total)),
            (name: t.setAside, detail: null, figure: number(setAside)),
            (name: t.available, detail: null, figure: number(available)),
          ],
          '',
        ),
      BudgetsResult(:final month, :final budgets) => (
        formatPeriod(month, t.localeName),
        [
          for (final b in budgets)
            (
              name: t.chatLeft(b.name),
              detail: t.goalProgress(number(b.spent), number(b.limit)),
              figure: number(b.left),
            ),
        ],
        t.chatNoBudget,
      ),
      GoalsResult(:final goals) => (
        t.chatToday,
        [
          for (final g in goals)
            (
              name: t.chatLeft(g.name),
              detail:
                  '${t.goalProgress(number(g.saved), number(g.target))}\n'
                  '${goalAdvice(g, ref.watch(todayProvider), t)}',
              figure: number(g.left),
            ),
        ],
        t.chatNoGoal,
      ),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.chatByCalpay(what), style: text.bodySmall),
          if (rows.isEmpty) Text(nothing, style: text.titleSmall),
          for (final r in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.name, style: text.labelLarge),
                          if (r.detail case final d?)
                            Text(d, style: text.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OneLine(
                          r.figure,
                          rows.length == 1
                              ? text.titleMedium?.copyWith(fontSize: 24)
                              : text.titleSmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
