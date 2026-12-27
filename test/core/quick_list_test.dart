import 'dart:convert';

import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/ai/quick_list.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = Day(2026, 12, 26);
  const Choices choices = (
    accounts: [
      (id: 'a1', name: 'Wave'),
      (id: 'a2', name: 'Espèces'),
      (id: 'a3', name: 'Banque'),
      (id: 'a4', name: 'Épargne'),
      (id: 'a5', name: 'Épargne'),
    ],
    expense: [(id: 'c1', name: 'Alimentation'), (id: 'c2', name: 'Transport')],
    income: [(id: 'c3', name: 'Salaire')],
  );

  Proposal one(Map<String, Object?> changes) => readQuickList(
    jsonEncode([
      {
        'label': 'Taxi',
        'kind': 'expense',
        'amount': 1500,
        'currency': 'FCFA',
        'date': null,
        'category': 'Transport',
        'account': null,
        ...changes,
      },
    ]),
    choices,
    today,
  ).single;

  test('what the text does not say: today, and the last account used', () {
    expect(one({}), (
      label: 'Taxi',
      kind: EntryKind.expense,
      amount: 1500,
      day: today,
      accountId: 'a1',
      categoryId: 'c2',
    ));
  });

  test('a wrong or unclear amount is left empty', () {
    for (final (Object? value, int? read) in [
      (2500, 2500),
      (2500.0, 2500),
      (null, null),
      (0, null),
      (-2500, null),
      (12.5, null),
      ('2500', null),
      (10000000000000, null),
      (1e300, null),
      ([2500], null),
    ]) {
      expect(one({'amount': value}).amount, read, reason: '$value');
    }
    for (final (Object? currency, int? read) in [
      ('fcfa', 1500),
      ('XOF', 1500),
      ('', 1500),
      (null, 1500),
      ('EUR', null),
      ('dollars', null),
      (5, null),
    ]) {
      expect(one({'currency': currency}).amount, read, reason: '$currency');
    }
  });

  test('an impossible date is left empty', () {
    for (final (Object? value, Day? read) in [
      ('2026-12-25', Day(2026, 12, 25)),
      ('', today),
      ('2026-12-27', null), // tomorrow
      ('2026-02-30', null),
      ('2026-13-01', null),
      ('2026-06-26', Day(2026, 6, 26)),
      ('2026-06-25', null),
      ('2025-12-25', null), // the year is wrong
      ('25/12/2026', null),
      ('yesterday', null),
      (20261225, null),
    ]) {
      expect(one({'date': value}).day, read, reason: '$value');
    }
  });

  test('an unknown account or category is left empty', () {
    for (final (Object? value, String? read) in [
      ('Banque', 'a3'),
      (' espèces ', 'a2'),
      ('Orange Money', null),
      ('Épargne', null), // two of them
      ('a3', null), // an ID is not a name
      (3, null),
    ]) {
      expect(one({'account': value}).accountId, read, reason: '$value');
    }
    expect(one({'category': 'Salaire'}).categoryId, isNull); // not an expense
    expect(one({'category': 'Voyages'}).categoryId, isNull);
    expect(one({'category': null}).categoryId, isNull);
    final income = one({'kind': 'income', 'category': 'salaire'});
    expect((income.kind, income.categoryId), (EntryKind.income, 'c3'));
    for (final kind in ['other', 'transfer', null, 1]) {
      final p = one({'kind': kind});
      expect((p.kind, p.categoryId), (null, null), reason: '$kind');
    }
  });

  test('missing fields and long names', () {
    final p = readQuickList('[{}]', choices, today).single;
    expect((p.label, p.kind, p.amount), ('', null, null));
    expect(one({'label': 'a\n b${'c' * 90}'}).label, startsWith('a bcc'));
    expect(one({'label': 'c' * 90}).label, hasLength(60));
  });

  // Given by gemini-3.5-flash-lite on 26 December 2026.
  test('recorded answers', () {
    List<(String, EntryKind?, int?, String?, String?, String?)> read(
      String answer,
    ) => [
      for (final p in readQuickList(answer, choices, today))
        (p.label, p.kind, p.amount, p.day?.iso, p.accountId, p.categoryId),
    ];
    const expense = EntryKind.expense;
    // "retrait 20000 de la banque, transféré 5k à maman par Wave"
    expect(
      read(
        '''[
        {"label":"retrait","kind":"other","amount":20000,"currency":"FCFA","date":null,"category":null,"account":"Banque"},
        {"label":"maman","kind":"expense","amount":5000,"currency":"FCFA","date":null,"category":"Famille","account":"Wave"}]''',
      ),
      [
        ('retrait', null, 20000, '2026-12-26', 'a3', null),
        ('maman', expense, 5000, '2026-12-26', 'a1', null),
      ],
    );
    // "samedi cinéma 3500, la semaine dernière coiffeur 4000, demain train 5000"
    expect(
      read(
        '''[
        {"label":"cinéma","kind":"expense","amount":3500,"currency":"FCFA","date":"2026-12-19","category":"Loisirs","account":null},
        {"label":"coiffeur","kind":"expense","amount":4000,"currency":"FCFA","date":"la semaine dernière","category":null,"account":null},
        {"label":"train","kind":"expense","amount":5000,"currency":"FCFA","date":"2026-12-27","category":"Transport","account":null}]''',
      ),
      [
        ('cinéma', expense, 3500, '2026-12-19', 'a1', null),
        ('coiffeur', expense, 4000, null, 'a1', null),
        ('train', expense, 5000, null, 'a1', 'c2'),
      ],
    );
    // "hôtel 45 euros, 3 cafés à 500, essence 15 000 par carte Orange Money"
    expect(
      read(
        '''[
        {"label":"hôtel","kind":"expense","amount":45,"currency":"euros","date":null,"category":null,"account":null},
        {"label":"3 cafés","kind":"expense","amount":null,"currency":"FCFA","date":null,"category":null,"account":null},
        {"label":"essence","kind":"expense","amount":15000,"currency":"FCFA","date":null,"category":"Transport","account":"Orange Money"}]''',
      ),
      [
        ('hôtel', expense, null, '2026-12-26', 'a1', null),
        ('3 cafés', expense, null, '2026-12-26', 'a1', null),
        ('essence', expense, 15000, '2026-12-26', null, 'c2'),
      ],
    );
  });

  test('the request holds the text, the names and the date only', () async {
    final sent = <AiRequest>[];
    final ai = AiGateway(
      agreed: () async => true,
      send: (r) async {
        sent.add(r);
        return '[]';
      },
    );
    await ai.readList('Taxi 1500 "Wave"', choices, today);
    expect(jsonDecode(sent.single.content), {
      'today': '2026-12-26',
      'weekday': 'Saturday',
      'yesterday': '2026-12-25',
      'lastDays': {
        'Friday': '2026-12-25',
        'Thursday': '2026-12-24',
        'Wednesday': '2026-12-23',
        'Tuesday': '2026-12-22',
        'Monday': '2026-12-21',
        'Sunday': '2026-12-20',
        'Saturday': '2026-12-19',
      },
      'accounts': ['Wave', 'Espèces', 'Banque', 'Épargne', 'Épargne'],
      'expenseCategories': ['Alimentation', 'Transport'],
      'incomeCategories': ['Salaire'],
      'text': 'Taxi 1500 "Wave"',
    });
    expect(sent.single.instruction, quickListInstruction);
  });
}
