import 'dart:convert';

import 'package:calpay/core/ai/chat.dart';
import 'package:calpay/core/data/chat_figures.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = Day(2026, 12, 25);
  const categories = {'Alimentation', 'Transport'};

  Map<String, Object?> call(
    String function, {
    Object? period,
    Object? date,
    Object? category,
  }) => {
    'function': function,
    'period': period,
    'date': date,
    'category': category,
  };
  ChatPlan plan(List<Object?> calls, {Object? text}) => readChatPlan(
    jsonEncode({'calls': calls, 'text': text}),
    '',
    categories,
    today,
  );

  test('the five functions, with the arguments each one takes', () {
    final december = Period.containing(PeriodKind.month, today);
    for (final (json, wanted) in [
      (
        call('getCashflow', period: 'year', date: '2025-03-10'),
        (
          function: ChatFunction.getCashflow,
          period: Period.containing(PeriodKind.year, Day(2025, 1, 1)),
          category: null,
        ),
      ),
      (
        call(
          'getCategoryTotals',
          period: 'month',
          date: '2026-12-31', // not come yet, but its month has started
          category: ' transport',
        ),
        (
          function: ChatFunction.getCategoryTotals,
          period: december,
          category: 'Transport',
        ),
      ),
      (
        call('getAccountBalances', period: ''),
        (
          function: ChatFunction.getAccountBalances,
          period: null,
          category: null,
        ),
      ),
      (
        call('getBudgetStatus', period: 'month', date: '2026-12-01'),
        (
          function: ChatFunction.getBudgetStatus,
          period: december,
          category: null,
        ),
      ),
      (
        call('getGoalProgress'),
        (function: ChatFunction.getGoalProgress, period: null, category: null),
      ),
    ]) {
      expect(plan([json]).calls, [wanted]);
    }
    // Twice the same: read once. A text that comes with calls is left out.
    final goals = call('getGoalProgress');
    final both = plan([goals, goals], text: 'Vous avez 5000 FCFA.');
    expect(both.calls, hasLength(1));
    expect(both.text, '');
    expect(plan([], text: ' Bonjour ').text, 'Bonjour');
    // A refusal wins over all that comes with it.
    final refused = readChatPlan(
      jsonEncode({
        'calls': [goals],
        'refusal': 'investment',
        'text': 'Achetez du bitcoin.',
      }),
      '',
      categories,
      today,
    );
    expect(refused, (
      calls: const <ChatCall>[],
      entries: false,
      text: '',
      refusal: ChatRefusal.investment,
    ));
  });

  test('an unknown function or a wrong argument refuses everything', () {
    final good = call('getGoalProgress');
    for (final bad in <Object?>[
      call('deleteEntry'),
      call('proposeEntries'), // comes with its own task
      call('getcashflow', period: 'month', date: '2026-12-01'),
      call(''),
      'getGoalProgress',
      null,
      call('getCashflow'),
      call('getCashflow', period: 'month'),
      call('getCashflow', date: '2026-12-01'),
      call('getCashflow', period: 'decade', date: '2026-12-01'),
      call('getCashflow', period: 5, date: '2026-12-01'),
      call('getCashflow', period: 'month', date: '2026-02-30'),
      call('getCashflow', period: 'month', date: 'December'),
      call('getCashflow', period: 'month', date: 20261201),
      call('getCashflow', period: 'month', date: '2027-01-01'),
      call('getCashflow', period: 'day', date: '2026-12-26'),
      call(
        'getCashflow',
        period: 'month',
        date: '2026-12-01',
        category: 'Transport',
      ),
      call(
        'getCategoryTotals',
        period: 'month',
        date: '2026-12-01',
        category: 'Voyages',
      ),
      call(
        'getCategoryTotals',
        period: 'month',
        date: '2026-12-01',
        category: ['Transport'],
      ),
      // Periods of budgets only.
      call('getCashflow', period: 'quarter', date: '2026-10-01'),
      call('getCashflow', period: 'halfYear', date: '2026-07-01'),
      call('getBudgetStatus', period: 'year', date: '2026-12-01'),
      call('getBudgetStatus', period: 'month'),
      // Today's balances would pass for those of November.
      call('getAccountBalances', date: '2026-11-01'),
      call('getAccountBalances', category: 'Transport'),
      call('getGoalProgress', period: 'month'),
    ]) {
      expect(() => plan([bad]), throwsFormatException, reason: '$bad');
      expect(() => plan([good, bad]), throwsFormatException, reason: '$bad');
    }
    expect(
      () => plan([
        for (var m = 1; m <= mostCalls + 1; m++)
          call('getCashflow', period: 'month', date: '2026-0$m-01'),
      ]),
      throwsFormatException,
    );
  });

  test('an answer without words or in another format is refused', () {
    for (final bad in [
      '',
      'Bonjour',
      '[]',
      'null',
      '{}',
      '{"calls": []}',
      '{"calls": [], "text": "  "}',
      '{"calls": [], "text": 5}',
      '{"calls": "getGoalProgress"}',
      '{"calls": [], "refusal": "other", "text": "Bonjour"}',
      jsonEncode({'calls': <Object>[], 'text': 'a' * 2001}),
    ]) {
      expect(
        () => readChatPlan(bad, '', categories, today),
        throwsFormatException,
        reason: bad,
      );
    }
    expect(readChatText('{"text": "54 000 FCFA"}'), '54 000 FCFA');
  });

  test('entries come alone', () {
    ChatPlan read(Map<String, Object?> answer) =>
        readChatPlan(jsonEncode(answer), 'Café 1000', categories, today);
    final balances = {'function': 'getAccountBalances'};
    final plan = read({'calls': <Object>[], 'entries': true, 'text': 'Noté.'});
    expect((plan.entries, plan.calls.length, plan.text), (true, 0, ''));
    // Refused, even said to be entries.
    final no = read({'entries': true, 'refusal': 'change'});
    expect((no.entries, no.refusal), (false, ChatRefusal.change));
    for (final bad in [
      {
        'calls': [balances],
        'entries': true,
      },
      {'entries': 'true', 'text': 'Noté.'},
      {'entries': false},
      {
        'calls': [
          {'function': 'proposeEntries'},
        ],
      },
    ]) {
      expect(() => read(bad), throwsFormatException, reason: '$bad');
    }
  });

  test('no amount without the figure of the app beside it', () {
    ChatPlan says(String text, {String question = ''}) => readChatPlan(
      jsonEncode({'calls': <Object>[], 'text': text}),
      question,
      categories,
      today,
    );
    for (final text in [
      'Vous avez 54 000 FCFA.',
      'Vous avez 54\u00a0000.',
      'You have 54,000.',
      'Il reste 50 FCFA.',
      'Cela fait 120000.',
      'Vous avez 2000 FCFA.', // not a year
    ]) {
      expect(
        () => says(text, question: '10 000 par mois pendant un an ?'),
        throwsFormatException,
        reason: text,
      );
    }
    for (final (text, question) in [
      ('Je ne peux pas ajouter 5 000 FCFA.', 'Ajoute 5000'),
      ('Le solde du 1er novembre 2026 n’est pas connu.', ''),
      ('Je peux montrer 2025, 2026 ou 3 mois.', ''),
    ]) {
      expect(says(text, question: question).text, text);
    }
  });

  test('what was asked before goes along without its figures', () {
    ChatTurn turn(int i, {bool figures = true}) => (
      question: 'Question $i',
      calls: [
        if (figures)
          (
            function: ChatFunction.getCategoryTotals,
            period: Period.containing(PeriodKind.month, today),
            category: 'Transport',
          ),
      ],
      entries: false,
      answer: 'Vous avez dépensé 54 000 FCFA.',
    );
    final json =
        jsonDecode(
              chatContent(
                'Et en novembre ?',
                [
                  for (var i = 1; i <= 5; i++) turn(i),
                  (
                    question: 'Café 1000',
                    calls: const [],
                    entries: true,
                    answer: 'J’ai préparé 1 écriture, pour 1 000 FCFA.',
                  ),
                  (
                    question: 'Bonjour',
                    calls: const [],
                    entries: false,
                    answer: 'Que voulez-vous savoir ?',
                  ),
                ],
                categories,
                today,
                'French',
              ),
            )
            as Map<String, Object?>;
    expect(json, {
      'question': 'Et en novembre ?',
      'answerIn': 'French',
      'today': '2026-12-25',
      'weekday': 'Friday',
      'yesterday': '2026-12-24',
      'lastWeek': '2026-12-14',
      'lastMonth': '2026-11-01',
      'lastYear': '2025-01-01',
      'categories': ['Alimentation', 'Transport'],
      'before': [
        for (var i = 4; i <= 5; i++)
          {
            'question': 'Question $i',
            'calls': [
              {
                'function': 'getCategoryTotals',
                'period': 'month',
                'date': '2026-12-01',
                'category': 'Transport',
              },
            ],
          },
        {'question': 'Café 1000', 'entries': true},
        {'question': 'Bonjour', 'text': 'Que voulez-vous savoir ?'},
      ],
    });
  });
}
