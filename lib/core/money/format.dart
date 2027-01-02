import 'package:intl/intl.dart';

import 'period.dart';

/// "2 500 FCFA" in French, "2,500 FCFA" in English. Never breaks across lines.
String formatFcfa(int amount, String locale) =>
    '${formatNumber(amount, locale)}\u00a0FCFA';

String formatNumber(int amount, String locale) {
  final digits = NumberFormat.decimalPattern(locale)
      .format(amount.abs())
      .replaceAll('\u202f', '\u00a0'); // the font has no narrow space
  return amount < 0 ? '\u2212$digits' : digits;
}

/// With a plus sign when positive, for net figures.
String formatSigned(int amount, String locale) =>
    '${amount > 0 ? '+' : ''}${formatNumber(amount, locale)}';

/// "Décembre 2026" or "December 2026".
String formatMonth(Day day, String locale) {
  return _capital(DateFormat.yMMMM(locale).format(day.utc));
}

/// "décembre 2026", inside a sentence.
String formatMonthInside(Day day, String locale) =>
    DateFormat.yMMMM(locale).format(day.utc);

/// "Vendredi 25 décembre 2026".
String formatDay(Day day, String locale) =>
    _capital(DateFormat.yMMMMEEEEd(locale).format(day.utc));

/// "vendredi 25 décembre", inside a sentence.
String formatWeekday(Day day, String locale) =>
    DateFormat.MMMMEEEEd(locale).format(day.utc);

/// "25 décembre 2026".
String formatShortDay(Day day, String locale) =>
    DateFormat.yMMMMd(locale).format(day.utc);

String formatPeriod(Period p, String locale) => switch (p.kind) {
  PeriodKind.day => formatDay(p.first, locale),
  PeriodKind.week =>
    '${DateFormat.MMMd(locale).format(p.first.utc)} \u2013 '
        '${DateFormat.yMMMd(locale).format(p.last.utc)}',
  PeriodKind.month => formatMonth(p.first, locale),
  PeriodKind.quarter || PeriodKind.halfYear =>
    '${_capital(DateFormat.MMMM(locale).format(p.first.utc))} \u2013 '
        '${formatMonthInside(p.last, locale)}',
  PeriodKind.year => '${p.first.year}',
};

/// Under a bar of the chart: "L", "7\u201313" or "J".
String formatBar(Period p, String locale) => switch (p.kind) {
  PeriodKind.day => _capital(DateFormat('EEEEE', locale).format(p.first.utc)),
  PeriodKind.week =>
    p.first == p.last ? '${p.first.day}' : '${p.first.day}\u2013${p.last.day}',
  PeriodKind.month => _capital(DateFormat('LLLLL', locale).format(p.first.utc)),
  // Never a bar.
  PeriodKind.quarter || PeriodKind.halfYear => formatPeriod(p, locale),
  PeriodKind.year => '${p.first.year}',
};

String _capital(String text) => text[0].toUpperCase() + text.substring(1);

/// For a field the owner can edit: always spaces between thousands, because a
/// comma would be read back as a decimal sign.
String formatTyped(int amount) => formatNumber(amount, 'fr');

/// A value kept as a whole number, such as cents or micros: 1250 with 2
/// [decimals] is "12,50". [trim] removes the zeros at the end.
String formatDecimal(
  int value,
  int decimals,
  String locale, {
  bool trim = false,
}) {
  final digits = '$value'.padLeft(decimals + 1, '0');
  final cut = digits.length - decimals;
  var fraction = digits.substring(cut);
  if (trim) fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  final whole = formatTyped(int.parse(digits.substring(0, cut)));
  if (fraction.isEmpty) return whole;
  return '$whole${NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP}$fraction';
}
