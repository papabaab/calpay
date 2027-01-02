/// Calendar dates and periods (architecture 8.5). The only place that knows
/// where a day, week, month or year starts and ends.
library;

/// A calendar date without a time zone, stored as "2026-12-25".
extension type const Day._(String iso) {
  factory Day(int year, int month, int day) =>
      Day._utc(DateTime.utc(year, month, day));
  factory Day.of(DateTime local) => Day(local.year, local.month, local.day);
  factory Day.parse(String iso) => Day._utc(DateTime.parse('${iso}T00:00:00Z'));

  /// Null when [text] is not a real date: 30 February would become 2 March.
  static Day? tryParse(String text) {
    if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(text)) return null;
    final day = Day.parse(text);
    return day.iso == text ? day : null;
  }

  factory Day._utc(DateTime d) => Day._(d.toIso8601String().substring(0, 10));

  /// UTC on purpose: days never have 23 or 25 hours there.
  DateTime get utc => DateTime.parse('${iso}T00:00:00Z');
  int get year => utc.year;
  int get month => utc.month;
  int get day => utc.day;

  Day plusDays(int n) => Day(year, month, day + n);
  bool isAfter(Day other) => iso.compareTo(other.iso) > 0;
  bool isBefore(Day other) => iso.compareTo(other.iso) < 0;
}

/// How often a recurring entry comes back.
enum Frequency {
  weekly,
  monthly,
  yearly;

  /// The due date number [n], where 0 is [first]. Always counted from [first]:
  /// a rule for the 31st falls on 28 February, then on 31 March again.
  Day due(Day first, int n) {
    if (this == weekly) return first.plusDays(7 * n);
    final month = first.month + (this == monthly ? n : 12 * n);
    final end = Day(first.year, month + 1, 0);
    return first.day >= end.day ? end : Day(first.year, month, first.day);
  }
}

enum PeriodKind { day, week, month, quarter, halfYear, year }

/// Both ends included.
class Period {
  const Period._(this.kind, this.first, this.last);

  factory Period.containing(PeriodKind kind, Day d) => switch (kind) {
    PeriodKind.day => Period._(kind, d, d),
    PeriodKind.week => () {
      final monday = d.plusDays(1 - d.utc.weekday);
      return Period._(kind, monday, monday.plusDays(6));
    }(),
    PeriodKind.month => Period._months(kind, d, 1),
    PeriodKind.quarter => Period._months(kind, d, 3),
    PeriodKind.halfYear => Period._months(kind, d, 6),
    PeriodKind.year => Period._months(kind, d, 12),
  };

  /// [n] months of the calendar, counted from January.
  factory Period._months(PeriodKind kind, Day d, int n) {
    final first = d.month - (d.month - 1) % n;
    return Period._(kind, Day(d.year, first, 1), Day(d.year, first + n, 0));
  }

  final PeriodKind kind;
  final Day first;
  final Day last;

  bool contains(Day d) => !d.isBefore(first) && !d.isAfter(last);

  Period get previous => Period.containing(kind, first.plusDays(-1));
  Period get next => Period.containing(kind, last.plusDays(1));

  /// The bars of the chart: days of a week, weeks of a month (cut at its
  /// edges), months of anything longer. A single day has none.
  List<Period> get parts {
    final smaller = switch (kind) {
      PeriodKind.day => null,
      PeriodKind.week => PeriodKind.day,
      PeriodKind.month => PeriodKind.week,
      PeriodKind.quarter ||
      PeriodKind.halfYear ||
      PeriodKind.year => PeriodKind.month,
    };
    if (smaller == null) return const [];
    final result = <Period>[];
    for (var day = first; !day.isAfter(last);) {
      final part = Period.containing(smaller, day);
      final end = part.last.isAfter(last) ? last : part.last;
      result.add(Period._(smaller, day, end));
      day = end.plusDays(1);
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is Period && other.kind == kind && other.first == first;
  @override
  int get hashCode => Object.hash(kind, first);
}
