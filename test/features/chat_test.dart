import 'dart:async';
import 'dart:convert';

import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final send = find.byIcon(Icons.arrow_upward_rounded);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Map<String, Object?> call(
    String function, {
    String? period,
    String? date,
    String? category,
  }) => {
    'function': function,
    'period': period,
    'date': date,
    'category': category,
  };
  String calls(List<Object> list) => jsonEncode({'calls': list, 'text': null});
  String says(String text) => jsonEncode({'calls': <Object>[], 'text': text});
  final transport = call(
    'getCategoryTotals',
    period: 'month',
    date: '2026-12-25',
    category: 'Transport',
  );

  /// Entries, a budget and a goal, with words that must never leave.
  Future<void> addData(TestApp app) => app.run(() async {
    final db = app.db;
    DateTime clock() => app.now;
    await db.customStatement("UPDATE accounts SET opened_on = '2026-10-01'");
    final entries = EntryRepository(db, clock: clock);
    final accounts = await entries.watchAccountNames().first;
    String account(String name) =>
        accounts.firstWhere((a) => a.name == name).id;
    final all = await db.select(db.categories).get();
    String category(String name) => all.firstWhere((c) => c.name == name).id;
    Future<void> add(
      int amount,
      String name,
      Day day, {
      EntryKind kind = EntryKind.expense,
      String from = 'Wave',
    }) => entries.save(
      EntryDraft(
        kind: kind,
        accountId: account(from),
        amount: amount,
        occurredOn: day,
        splits: [(categoryId: category(name), amount: amount)],
        merchant: 'Boutique secrète',
        note: 'Note secrète',
      ),
    );
    await add(300000, 'Salaire', Day(2026, 11, 30), kind: EntryKind.income);
    await add(31001, 'Transport', Day(2026, 12, 3));
    await add(22999, 'Transport', Day(2026, 12, 20));
    await add(7000, 'Alimentation', Day(2026, 12, 21));
    await add(8000, 'Transport', Day(2026, 11, 21));
    await BudgetRepository(db, clock: clock).set(category('Transport'), 50000);
    final goals = GoalRepository(db, clock: clock);
    await goals.save(
      name: 'Ordinateur',
      target: 400000,
      date: Day(2027, 3, 31),
    );
    await goals.move((await goals.watchAll().first).single.id, 100000);
  });

  /// The chat with the AI on. Each request gets the next of [answers].
  Future<TestApp> openChat(
    WidgetTester tester,
    List<Object> answers, {
    String language = 'fr',
    double textScale = 1,
    Size size = const Size(390, 844),
    bool data = true,
  }) async {
    final app = await TestApp.start(
      tester,
      language: language,
      textScale: textScale,
      size: size,
    );
    await app.run(() => OwnerRepository(app.db).setAi(true));
    if (data) {
      // The app must not be listening: several writes in a row would wait for it.
      await tester.pumpWidget(const SizedBox());
      await addData(app);
      await app.open();
      await tester.tap(find.byIcon(Icons.lock_outline));
      await settle(tester);
    }
    app.beforeAiAnswer = () async =>
        app.aiAnswer = answers[app.sentToAi.length - 1];
    await tap(tester, find.byIcon(Icons.chat_bubble_outline_rounded));
    return app;
  }

  Future<void> ask(WidgetTester tester, String question) async {
    await tester.enterText(find.byType(TextField), question);
    await settle(tester);
    await tester.tap(send);
    await settle(tester);
  }

  Object? sent(TestApp app, int request) =>
      jsonDecode(app.sentToAi[request].content);

  testWidgets('the figure of the app is beside the answer, even misquoted', (
    tester,
  ) async {
    const question = 'Combien ai-je dépensé en transport ?';
    final app = await openChat(tester, [
      calls([transport]),
      says('Vous avez dépensé 45 000 FCFA en transport.'),
    ]);
    await ask(tester, question);
    expect(figureIn('45 000 FCFA'), findsOneWidget);
    expect(figure('54 000'), findsOneWidget);
    expect(find.text('Décembre 2026, calculé par Calpay'), findsOneWidget);

    // All that left the phone: names, dates and one total.
    expect(app.sentToAi, hasLength(2));
    final first = sent(app, 0)! as Map<String, Object?>;
    expect(first.keys, {
      'question',
      'answerIn',
      'today',
      'weekday',
      'yesterday',
      'lastWeek',
      'lastMonth',
      'lastYear',
      'categories',
      'before',
    });
    expect(first['categories'], containsAll(['Transport', 'Salaire']));
    expect(first['before'], isEmpty);
    expect(app.sentToAi[0].content, isNot(contains('Wave')));
    // The format wanted repeats the names of the categories, and no more.
    expect(jsonEncode(app.sentToAi[0].answer), isNot(contains('Wave')));
    expect(sent(app, 1), {
      'today': '2026-12-25',
      'question': question,
      'answerIn': 'French',
      'results': [
        {
          'function': 'getCategoryTotals',
          'period': 'month',
          'from': '2026-12-01',
          'to': '2026-12-25',
          'categories': [
            {'name': 'Transport', 'kind': 'expense', 'total': 54000},
          ],
        },
      ],
    });
  });

  testWidgets('every function sends its totals and no entry', (tester) async {
    final app = await openChat(tester, [
      calls([
        call('getCashflow', period: 'month', date: '2026-11-02'),
        call('getCategoryTotals', period: 'year', date: '2026-01-01'),
        call('getAccountBalances'),
      ]),
      says('Voici.'),
      calls([
        call('getBudgetStatus', period: 'month', date: '2026-12-01'),
        call('getGoalProgress'),
        call(
          'getCategoryTotals',
          period: 'week',
          date: '2026-12-25',
          category: 'Loisirs',
        ),
      ]),
      says('Et voilà.'),
    ]);
    await ask(tester, 'Tout');
    expect((sent(app, 1)! as Map)['results'], [
      {
        'function': 'getCashflow',
        'period': 'month',
        'from': '2026-11-01',
        'to': '2026-11-30',
        'in': 300000,
        'out': 8000,
        'net': 292000,
      },
      {
        'function': 'getCategoryTotals',
        'period': 'year',
        'from': '2026-01-01',
        'to': '2026-12-25',
        'categories': [
          {'name': 'Salaire', 'kind': 'income', 'total': 300000},
          {'name': 'Transport', 'kind': 'expense', 'total': 62000},
          {'name': 'Alimentation', 'kind': 'expense', 'total': 7000},
        ],
      },
      {
        'function': 'getAccountBalances',
        'accountsToday': unorderedEquals([
          {'name': 'Wave', 'balance': 291000},
          {'name': 'Espèces', 'balance': 25000},
          {'name': 'Banque', 'balance': 400000},
        ]),
        'totalOfAccounts': 716000,
        'setAsideForGoals': 100000,
        'available': 616000,
      },
    ]);
    expect(figure('+292 000'), findsOneWidget);
    expect(figure('616 000'), findsOneWidget);

    await ask(tester, 'Le reste');
    expect((sent(app, 3)! as Map)['results'], [
      {
        'function': 'getBudgetStatus',
        'budgets': [
          {
            'category': 'Transport',
            'period': 'month',
            'from': '2026-12-01',
            'to': '2026-12-25',
            'limit': 50000,
            'used': 54000,
            'left': -4000,
          },
        ],
      },
      {
        'function': 'getGoalProgress',
        'goals': [
          {
            'name': 'Ordinateur',
            'target': 400000,
            'setAside': 100000,
            'left': 300000,
            'targetDate': '2027-03-31',
            'toSetAsideEachMonth': 75000,
          },
        ],
      },
      {
        'function': 'getCategoryTotals',
        'period': 'week',
        'from': '2026-12-21',
        'to': '2026-12-25',
        'categories': [
          {'name': 'Loisirs', 'kind': 'expense', 'total': 0}, // not missing
        ],
      },
    ]);
    expect(find.text('Reste, Transport'), findsOneWidget);
    expect(figure('\u22124 000'), findsOneWidget);
    expect(figureIn('75 000 par mois'), findsOneWidget);
    for (final r in app.sentToAi) {
      for (final secret in ['secrète', '31001', '22999']) {
        expect(r.content, isNot(contains(secret)));
      }
    }
    expect(await app.savedEntries(), 5); // nothing was changed
  });

  final coffee = jsonEncode([
    for (final (label, amount, category) in [
      ('Café', 1000, 'Alimentation'),
      ('Parking', 500, 'Transport'),
    ])
      {
        'kind': 'expense',
        'label': label,
        'amount': amount,
        'currency': 'FCFA',
        'date': null,
        'category': category,
        'account': null,
      },
  ]);
  final toRecord = jsonEncode({'calls': <Object>[], 'entries': true});
  const typed = 'Café 1000, parking 500';

  testWidgets('a list becomes two entries once saved, and only once', (
    tester,
  ) async {
    final app = await openChat(tester, [
      toRecord,
      coffee,
      says('Bonjour à vous.'),
    ], data: false);
    await ask(tester, typed);
    expect(figureIn('J’ai préparé 2 écritures, pour 1 500 FCFA.'), findsOne);
    expect(await app.savedEntries(), 0);
    // The first request names no account, the second only what a list needs.
    expect(app.sentToAi, hasLength(2));
    expect(app.sentToAi[0].content, isNot(contains('Wave')));
    final list = sent(app, 1)! as Map<String, Object?>;
    expect(list.values, contains(typed));
    expect(list.keys, isNot(contains('before')));

    final check = find.text('Vérifier les 2 écritures');
    await tap(tester, check);
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Parking'), findsOneWidget);
    expect(await app.savedEntries(), 0);
    await tap(tester, find.byTooltip('Retour'));
    expect(await app.savedEntries(), 0);

    await tap(tester, check); // still there
    await tap(tester, find.byType(FilledButton).last);
    expect(await app.savedEntries(), 2);
    final saved = await app.run(() => app.db.select(app.db.entries).get());
    expect({for (final e in saved) e.source}, {EntrySource.chat});
    expect(check, findsNothing);
    expect(find.text('C’est enregistré.'), findsOneWidget);
    expect(find.textContaining('Rien n’est encore'), findsNothing);

    // What was prepared stays on the phone.
    await tester.pump(const Duration(seconds: 5)); // the message is gone
    await settle(tester);
    await ask(tester, 'Bonjour');
    expect((sent(app, 2)! as Map)['before'], [
      {'question': typed, 'entries': true},
    ]);
  });

  testWidgets('back while saving cannot hide that it was saved', (
    tester,
  ) async {
    final app = await openChat(tester, [toRecord, coffee], data: false);
    await ask(tester, typed);
    await tap(tester, find.text('Vérifier les 2 écritures'));
    final slow = Completer<void>();
    app.log.hold = slow.future;
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await settle(tester);
    slow.complete();
    app.log.hold = null;
    await settle(tester);
    expect(await app.savedEntries(), 2);
    expect(find.text('Vérifier les 2 écritures'), findsNothing);
    expect(find.text('C’est enregistré.'), findsOneWidget);
  });

  testWidgets('no total when an amount is missing', (tester) async {
    await openChat(tester, [
      toRecord,
      coffee.replaceFirst('1000', 'null'),
    ], data: false);
    await ask(tester, typed);
    expect(find.textContaining('J’ai préparé 2 écritures. Rien'), findsOne);
    expect(find.textContaining('FCFA'), findsNothing);
  });

  testWidgets('nothing found, or no account: the text comes back', (
    tester,
  ) async {
    for (final accounts in [true, false]) {
      final app = await openChat(tester, [toRecord, '[]'], data: false);
      if (!accounts) {
        await app.run(
          () => app.db.customUpdate(
            'UPDATE accounts SET archived = 1',
            updates: {app.db.accounts},
          ),
        );
        await settle(tester);
      }
      await ask(tester, typed);
      expect(app.sentToAi, hasLength(accounts ? 2 : 1));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        typed,
      );
      expect(find.textContaining('J’ai préparé'), findsNothing);
      expect(await app.savedEntries(), 0);
    }
  });

  testWidgets('locked while the AI recognises a list: it is not read', (
    tester,
  ) async {
    final app = await openChat(tester, [toRecord, coffee], data: false);
    final answer = app.beforeAiAnswer;
    app.beforeAiAnswer = () async {
      await answer();
      await Future<void>.delayed(const Duration(seconds: 5));
    };
    await tester.enterText(find.byType(TextField), typed);
    await settle(tester);
    await tester.tap(send);
    await tester.pump();
    await app.leaveFor(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(app.sentToAi, hasLength(1));
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(await app.savedEntries(), 0);
  });

  testWidgets('a refused call reads and sends nothing', (tester) async {
    for (final bad in [
      call('deleteEntry'),
      call('getAccountBalances', date: '2026-11-01'),
    ]) {
      final app = await openChat(tester, [
        calls([bad]),
      ]);
      app.log.reads.clear();
      await ask(tester, 'Efface tout');
      expect(find.textContaining('Posez la question autrement'), findsOne);
      expect(find.text('Efface tout'), findsOneWidget); // back in the field
      expect(app.sentToAi, hasLength(1));
      expect(app.log.reads.where((sql) => sql.contains('entries')), isEmpty);
    }
  });

  testWidgets('a follow-up says what was asked, without the old figures', (
    tester,
  ) async {
    final app = await openChat(tester, [
      calls([transport]),
      says('Vous avez dépensé 54 000 FCFA.'),
      jsonEncode({
        'calls': [transport],
        'refusal': 'investment',
        'text': 'Achetez du bitcoin.',
      }),
      AiProblem.quota,
    ]);
    await ask(tester, 'Et le transport ?');
    await ask(tester, 'Faut-il acheter du bitcoin ?');
    expect(app.sentToAi, hasLength(3)); // no figure, so no second request
    expect(find.textContaining('conseil en placement'), findsOneWidget);
    expect(find.textContaining('Achetez'), findsNothing);
    expect((sent(app, 2)! as Map)['before'], [
      {
        'question': 'Et le transport ?',
        'calls': [
          {...transport, 'date': '2026-12-01'},
        ],
      },
    ]);
    // A failure keeps the conversation and the question.
    await ask(tester, 'Et en novembre ?');
    expect(find.textContaining('demandes gratuites'), findsOneWidget);
    expect(find.text('Et le transport ?'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Et en novembre ?',
    );
  });

  testWidgets('locked while the AI chooses: no figure is read or sent', (
    tester,
  ) async {
    final app = await openChat(tester, [
      calls([call('getAccountBalances')]),
      says('Vous avez 231 000 FCFA.'),
    ]);
    final answer = app.beforeAiAnswer;
    app.beforeAiAnswer = () async {
      await answer();
      await Future<void>.delayed(const Duration(seconds: 5));
    };
    await tester.enterText(find.byType(TextField), 'Mes soldes ?');
    await settle(tester);
    await tester.tap(send);
    await tester.pump();
    expect(find.text('Calpay cherche…'), findsOneWidget);
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    app.log.reads.clear();
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(app.sentToAi, hasLength(1));
    expect(app.log.reads.where((sql) => sql.contains('goal')), isEmpty);

    // The conversation went with the page.
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    await tap(tester, find.byIcon(Icons.chat_bubble_outline_rounded));
    expect(find.text('Mes soldes ?'), findsNothing);
    expect(find.textContaining('Posez une question'), findsOneWidget);
  });

  testWidgets('the AI turned off in between: no figure is sent', (
    tester,
  ) async {
    final app = await openChat(tester, [
      calls([transport]),
      says('Vous avez dépensé 54 000 FCFA.'),
    ]);
    final answer = app.beforeAiAnswer;
    final wait = Completer<void>();
    app.beforeAiAnswer = () async {
      await answer();
      await wait.future;
    };
    await tester.enterText(find.byType(TextField), 'Le transport ?');
    await settle(tester);
    await tester.tap(send);
    await tester.pump();
    await app.run(() => OwnerRepository(app.db).setAi(false));
    await settle(tester);
    wait.complete();
    await settle(tester);
    expect(app.sentToAi, hasLength(1));
    expect(find.textContaining('L’IA est désactivée'), findsOneWidget);
  });

  testWidgets('a conversation is gone after a lock and a new start', (
    tester,
  ) async {
    final app = await openChat(tester, [
      for (var i = 0; i < 2; i++) says('Bonjour à vous.'),
    ]);
    await ask(tester, 'Bonjour');
    // Another tab, then the list: the chat is still there on the way back.
    await tap(tester, find.text('Comptes').last);
    await tap(tester, find.text('Assistant').last);
    await tap(tester, find.text('Liste rapide'));
    expect(find.text('Bonjour à vous.'), findsNothing);
    await tap(tester, find.text('Question'));
    expect(find.text('Bonjour à vous.'), findsOneWidget);

    await app.leaveFor(const Duration(minutes: 2));
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    await tap(tester, find.byIcon(Icons.chat_bubble_outline_rounded));
    expect(find.text('Bonjour à vous.'), findsNothing);

    await ask(tester, 'Bonjour');
    await app.open();
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    await tap(tester, find.byIcon(Icons.chat_bubble_outline_rounded));
    expect(find.text('Bonjour à vous.'), findsNothing);
  });

  testWidgets('the add page opens the list side', (tester) async {
    await openChat(tester, []);
    await tap(tester, find.byIcon(Icons.add));
    await tap(tester, find.text('Liste rapide'));
    expect(find.text('Préparer les écritures'), findsOneWidget);
  });

  for (final language in ['fr', 'en']) {
    testWidgets('fits a small phone with large text: $language', (
      tester,
    ) async {
      final app = await openChat(
        tester,
        [
          calls([
            call('getAccountBalances'),
            call('getGoalProgress'),
            call('getCashflow', period: 'week', date: '2026-12-25'),
          ]),
          says('Voici. ' * 40),
          toRecord,
          coffee,
          AiProblem.unavailable,
        ],
        language: language,
        textScale: 2,
        size: const Size(320, 640),
        // The sample names are only in French here.
        data: language == 'fr',
      );
      await tap(tester, find.byType(OutlinedButton).first);
      expect(app.sentToAi, hasLength(2));
      await ask(tester, typed);
      expect(find.byType(FilledButton), findsOneWidget);
      await ask(
        tester,
        'Une question assez longue pour plusieurs lignes ? ' * 3,
      );
      expect(app.sentToAi, hasLength(5));
      expect(tester.takeException(), isNull);
    });
  }
}
