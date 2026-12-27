import 'dart:io';

import 'package:calpay/core/money/format.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('conversion', () {
    test('12.50 EUR at 655.957 is 8 199 FCFA', () {
      expect(toFcfa(1250, Currency.eur, 655957000), 8199);
    });
    test('halves round away from zero', () {
      expect(toFcfa(1, Currency.eur, 50 * rateScale), 1); // 0.5
      expect(toFcfa(1, Currency.eur, 49 * rateScale), 0); // 0.49
      expect(toFcfa(5, Currency.eur, 50 * rateScale), 3); // 2.5
      expect(toFcfa(-5, Currency.eur, 50 * rateScale), -3);
    });
    test('very large values do not overflow', () {
      expect(toFcfa(100000000000, Currency.usd, 600 * rateScale), 600000000000);
    });
  });

  group('typed amounts', () {
    test('FCFA', () {
      expect(parseAmount('2500', Currency.xof), 2500);
      expect(parseAmount('2 500', Currency.xof), 2500);
      expect(parseAmount('2\u202f500', Currency.xof), 2500);
    });
    test('decimals are refused in FCFA', () {
      expect(parseAmount('12,50', Currency.xof), isNull);
      expect(parseAmount('12.5', Currency.xof), isNull);
    });
    test('euros', () {
      expect(parseAmount('12,50', Currency.eur), 1250);
      expect(parseAmount('12.5', Currency.eur), 1250);
      expect(parseAmount('12', Currency.eur), 1200);
      expect(parseAmount('12,505', Currency.eur), isNull);
    });
    test('nonsense, zero, negative and huge values are refused', () {
      for (final t in ['', '0', '-5', 'abc', '1,2,3', '9' * 14]) {
        expect(parseAmount(t, Currency.xof), isNull, reason: t);
      }
    });
    test('rate', () => expect(parseRate('655,957'), 655957000));
  });

  test('splits must add up exactly', () {
    expect(splitsMatch(11400, [8900, 2500]), isTrue);
    expect(splitsMatch(11400, [8900, 2499]), isFalse);
    expect(splitsMatch(100, [200, -100]), isFalse);
    expect(splitsMatch(0, []), isFalse);
  });

  group('suggested monthly amount for a goal', () {
    int s(int left, int y, int m, int ty, int tm) => suggestedMonthly(
      left: left,
      year: y,
      month: m,
      targetYear: ty,
      targetMonth: tm,
    );
    test('current month included, rounded up', () {
      expect(s(100, 2026, 12, 2027, 2), 34);
      expect(s(510000, 2026, 12, 2027, 11), 42500);
    });
    test('last month, late, and reached', () {
      expect(s(100, 2026, 12, 2026, 12), 100);
      expect(s(100, 2027, 1, 2026, 12), 100);
      expect(s(0, 2026, 12, 2027, 11), 0);
    });
  });

  group('periods', () {
    (String, String) p(PeriodKind k, Day d) {
      final x = Period.containing(k, d);
      return (x.first.iso, x.last.iso);
    }

    test('weeks start on Monday, also across a new year', () {
      expect(p(PeriodKind.week, Day(2026, 12, 25)), (
        '2026-12-21',
        '2026-12-27',
      ));
      expect(p(PeriodKind.week, Day(2027, 1, 1)), ('2026-12-28', '2027-01-03'));
      expect(p(PeriodKind.week, Day(2026, 12, 21)).$1, '2026-12-21');
      expect(p(PeriodKind.week, Day(2026, 12, 27)).$1, '2026-12-21');
    });
    test('months, with and without a leap day', () {
      expect(p(PeriodKind.month, Day(2026, 2, 10)), (
        '2026-02-01',
        '2026-02-28',
      ));
      expect(p(PeriodKind.month, Day(2028, 2, 29)), (
        '2028-02-01',
        '2028-02-29',
      ));
      expect(p(PeriodKind.month, Day(2026, 12, 25)), (
        '2026-12-01',
        '2026-12-31',
      ));
    });
    test('previous and next', () {
      final dec = Period.containing(PeriodKind.month, Day(2026, 12, 25));
      expect(dec.next.first.iso, '2027-01-01');
      expect(dec.previous.last.iso, '2026-11-30');
      expect(dec.next.previous, dec);
      final leap = Period.containing(PeriodKind.day, Day(2028, 2, 28));
      expect(leap.next.first.iso, '2028-02-29');
      final year = Period.containing(PeriodKind.year, Day(2026, 5, 1));
      expect((year.first.iso, year.last.iso), ('2026-01-01', '2026-12-31'));
    });
  });

  test('no decimal number type in the money code', () {
    for (final f in Directory('lib/core/money').listSync().whereType<File>()) {
      expect(
        RegExp(r'\b(double|num)\b').hasMatch(f.readAsStringSync()),
        isFalse,
        reason: f.path,
      );
    }
  });

  test('balances can be zero or negative', () {
    expect(parseBalance('0'), 0);
    expect(parseBalance('-2 500'), -2500);
    expect(parseBalance('\u22122\u00a0500'), -2500);
    expect(parseBalance('25 000'), 25000);
    expect(parseBalance(''), null);
    expect(parseBalance('1,5'), null);
    expect(parseBalance('--5'), null);
  });

  test('what a field shows is read back the same', () {
    for (final n in [1, 2500, 1234567]) {
      expect(parseAmount(formatTyped(n), Currency.xof), n);
      for (final l in ['fr', 'en']) {
        expect(parseAmount(formatDecimal(n, 2, l), Currency.eur), n);
        expect(parseRate(formatDecimal(n, 6, l, trim: true)), n);
      }
    }
    expect(formatDecimal(655957000, 6, 'fr', trim: true), '655,957');
  });

  test('a month is cut in weeks that stay inside it', () {
    final parts = Period.containing(PeriodKind.month, Day(2026, 12, 25)).parts;
    expect(parts.map((p) => (p.first.day, p.last.day)), [
      (1, 6), (7, 13), (14, 20), (21, 27), (28, 31), //
    ]);
    int count(PeriodKind k) =>
        Period.containing(k, Day(2026, 3, 1)).parts.length;
    expect(count(PeriodKind.day), 0);
    expect(count(PeriodKind.week), 7);
    expect(count(PeriodKind.month), 6);
    expect(count(PeriodKind.year), 12);
  });
}
