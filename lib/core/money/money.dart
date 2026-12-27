/// Money rules (architecture 8.1). Amounts are whole numbers in the smallest
/// unit of their currency. No decimal number type is ever used for money.
library;

enum Currency {
  xof('FCFA', 0),
  eur('EUR', 2),
  usd('USD', 2);

  const Currency(this.label, this.decimals);
  final String label;
  final int decimals;
}

/// Number of micros in one unit of an exchange rate.
const rateScale = 1000000;

/// 9 999 999 999 999: far above any real amount, far below the 64-bit limit.
const maxAmount = 9999999999999;

int _pow10(int n) => n == 0 ? 1 : 10 * _pow10(n - 1);

/// FCFA value of [originalAmount], which is in the smallest unit of [currency].
/// [rateMicros] is the FCFA value of one major unit (one euro), x 1 000 000.
/// Rounded to the nearest franc, halves away from zero.
int toFcfa(int originalAmount, Currency currency, int rateMicros) {
  // BigInt: the product of two large typed values can pass 64 bits.
  final product = BigInt.from(originalAmount.abs()) * BigInt.from(rateMicros);
  final divisor = BigInt.from(rateScale * _pow10(currency.decimals));
  final rounded = (product * BigInt.two + divisor) ~/ (divisor * BigInt.two);
  return originalAmount < 0 ? -rounded.toInt() : rounded.toInt();
}

/// Reads "2 500", "2500" or "12,50". Returns null when it is not a valid
/// positive amount for [currency], for example decimals in FCFA.
int? parseAmount(String text, Currency currency) =>
    _parseFixed(text, currency.decimals);

/// Reads a balance in FCFA, which can be zero or below zero.
int? parseBalance(String text) {
  final clean = text.trim().replaceFirst('\u2212', '-');
  final negative = clean.startsWith('-');
  final digits = negative ? clean.substring(1) : clean;
  if (RegExp(r'^0+$').hasMatch(digits)) return 0;
  final amount = parseAmount(digits, Currency.xof);
  return amount == null || !negative ? amount : -amount;
}

/// Reads a rate such as "655,957". Returns micros, or null.
int? parseRate(String text) => _parseFixed(text, 6);

int? _parseFixed(String text, int decimals) {
  // Plain, no-break and narrow no-break spaces separate thousands.
  final clean = text.replaceAll(RegExp(r'[ \u00a0\u202f]'), '');
  final match = RegExp(r'^(\d{1,13})(?:[.,](\d+))?$').firstMatch(clean);
  if (match == null) return null;
  final fraction = match[2] ?? '';
  if (fraction.length > decimals) return null;
  final value = int.parse(match[1]! + fraction.padRight(decimals, '0'));
  return value > 0 && value <= maxAmount ? value : null;
}

/// The parts of an entry must add up exactly to its amount.
bool splitsMatch(int amount, Iterable<int> parts) =>
    parts.isNotEmpty &&
    parts.every((p) => p > 0) &&
    parts.fold(0, (a, b) => a + b) == amount;

/// What is left divided by the months remaining, current month included,
/// rounded up to the franc. After the target month, all that is left.
int suggestedMonthly({
  required int left,
  required int year,
  required int month,
  required int targetYear,
  required int targetMonth,
}) {
  if (left <= 0) return 0;
  final months = (targetYear - year) * 12 + targetMonth - month + 1;
  return months <= 1 ? left : (left + months - 1) ~/ months;
}
