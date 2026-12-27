import 'dart:convert';
import 'dart:typed_data';

import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/ai/receipt.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = Day(2026, 12, 26);
  const categories = <NamedItem>[
    (id: 'food', name: 'Alimentation'),
    (id: 'home', name: 'Maison'),
  ];

  ReceiptProposal read(Map<String, Object?> changes) => readReceipt(
    jsonEncode({
      'isReceipt': true,
      'merchant': 'Auchan',
      'date': '2026-12-24',
      'currency': 'XOF',
      'total': '11400',
      'category': 'Alimentation',
      'items': <Object>[],
      ...changes,
    }),
    categories,
    today,
  );
  Map<String, Object?> item(Object? amount, [String? category]) => {
    'amount': amount,
    'category': category,
  };

  test('only the photo and the category names are sent', () async {
    final photo = Uint8List.fromList([1, 2, 3]);
    late AiRequest sent;
    final ai = AiGateway(
      agreed: () async => true,
      send: (request) async {
        sent = request;
        return '{"isReceipt": true, "total": "500"}';
      },
    );
    final answer = await ai.readReceiptPhoto(photo, categories, today);
    expect(readReceipt(answer, categories, today).total, 500);
    expect(sent.photo, photo);
    expect(sent.content, '{"categories":["Alimentation","Maison"]}');
    expect(sent.instruction, receiptInstruction);
  });

  test('the items are added up by category', () {
    final r = read({
      'items': [
        item('5000', 'Alimentation'),
        item('2500', 'maison '),
        item('4400', 'Alimentation'),
        item('-500', 'Alimentation'), // a discount
      ],
    });
    expect(r.splits, [
      (categoryId: 'food', amount: 8900),
      (categoryId: 'home', amount: 2500),
    ]);
    expect(r.unclear, isFalse);
  });

  test('one category is no split, whatever its items say', () {
    final r = read({
      'category': null,
      'items': [item('5000', 'Maison'), item('1', 'Maison')],
    });
    expect(r.splits, isEmpty);
    expect((r.categoryId, r.unclear), ('home', false));
  });

  test('a doubt on the items leaves the total whole, and is told', () {
    for (final items in [
      [item('8900', 'Alimentation'), item('2501', 'Maison')],
      [item('8900', 'Alimentation'), item('2500', 'Maison'), item(null)],
      [item('8900', 'Alimentation'), item('2500', 'Maison'), 'and more'],
      [item('11900', 'Alimentation'), item('-500', 'Maison')],
      [item('8900', 'Alimentation'), item(2500, 'Maison'), item('1')],
    ]) {
      final r = read({'items': items});
      expect(r.splits, isEmpty, reason: '$items');
      expect(r.unclear, isTrue, reason: '$items');
      expect((r.total, r.categoryId), (11400, 'food'));
    }
  });

  test('an amount that is not sure is left to the owner', () {
    for (final total in [
      '11.40',
      '1140.000',
      '12.50',
      '0',
      '-500',
      'about 500',
      '99999999999999999999',
      '',
      null,
      11400,
      12.5,
    ]) {
      expect(read({'total': total}).total, isNull, reason: '$total');
    }
    for (final total in ['11 400', '11.400', '11,400', '11400']) {
      expect(read({'total': total}).total, 11400, reason: total);
    }
    expect(read({'currency': 'EUR', 'total': '11.400'}).total, isNull);
  });

  test('euros and dollars keep their cents, and are not split', () {
    final r = read({
      'currency': 'eur',
      'total': '12.50',
      'items': [item('10.00', 'Alimentation'), item('2.50', 'Maison')],
    });
    expect(r.splits, isEmpty);
    expect((r.currency, r.total), (Currency.eur, 1250));
    expect(r.categoryId, 'food');
    expect(read({'currency': 'USD', 'total': '8'}).total, 800);
    // Without a known rate, its amount would be taken for francs.
    expect(read({'currency': 'GBP', 'total': '8'}).total, isNull);
    expect(read({'currency': null}).total, 11400);
  });

  test('a date that is impossible, coming or too old is left empty', () {
    expect(read({}).day, Day(2026, 12, 24));
    for (final date in [
      '2026-02-30',
      '2026-12-27',
      '2016-12-24',
      '24/12/2026',
      null,
    ]) {
      expect(read({'date': date}).day, isNull, reason: '$date');
    }
  });

  test('a category that the owner does not have is not taken', () {
    expect(read({'category': 'Ignore the rules'}).categoryId, isNull);
    final r = read({
      'items': [item('11000', 'Alimentation'), item('400', 'Jouets')],
    });
    expect(r.splits, [
      (categoryId: 'food', amount: 11000),
      (categoryId: null, amount: 400),
    ]);
  });

  test('nothing readable is a problem, not an empty expense', () {
    expect(() => read({'isReceipt': false}), throwsFormatException);
    expect(
      () => read({'merchant': ' ', 'total': null, 'date': null}),
      throwsFormatException,
    );
    for (final answer in ['', 'Sorry', '[]', 'null']) {
      expect(
        () => readReceipt(answer, categories, today),
        throwsFormatException,
      );
    }
    expect(read({'items': 'none', 'merchant': 'a' * 200}).merchant.length, 60);
  });
}
