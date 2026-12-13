/// The one PKR formatter for the whole app (Phase 5).
///
/// Before this, screens mixed `PKR 5000`, `Rs. 5000` and `Rs. 5K` with no
/// thousands separators. Use [formatPkr] wherever an exact amount is
/// shown and [formatPkrCompact] only in tight stat cards.
///
/// Pure functions — unit-testable without Flutter.

/// Exact amount with thousands separators, e.g. `PKR 12,500`.
/// Negative amounts render as `-PKR 1,200`.
String formatPkr(num amount, {bool withSymbol = true, int decimalDigits = 0}) {
  final negative = amount < 0;
  final fixed = amount.abs().toStringAsFixed(decimalDigits);
  final dot = fixed.indexOf('.');
  final whole = dot == -1 ? fixed : fixed.substring(0, dot);
  final fraction = dot == -1 ? '' : fixed.substring(dot);
  final grouped = _groupThousands(whole);
  final sign = negative ? '-' : '';
  final symbol = withSymbol ? 'PKR ' : '';
  return '$sign$symbol$grouped$fraction';
}

/// Compact amount for stat cards, e.g. `PKR 950`, `PKR 12.5K`,
/// `PKR 1.2M`. Trailing `.0` is dropped (`PKR 12K`, not `PKR 12.0K`).
String formatPkrCompact(num amount) {
  final negative = amount < 0;
  final abs = amount.abs();
  final sign = negative ? '-' : '';
  if (abs < 1000) return '${sign}PKR ${abs.toStringAsFixed(0)}';
  if (abs < 1000000) {
    return '${sign}PKR ${_trimTrailingZero(abs / 1000)}K';
  }
  return '${sign}PKR ${_trimTrailingZero(abs / 1000000)}M';
}

String _trimTrailingZero(double value) {
  final fixed = value.toStringAsFixed(1);
  return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
}

String _groupThousands(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
