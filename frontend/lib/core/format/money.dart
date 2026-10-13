/// Shared INR money formatting (owner decision: INR only, rupee sign, Indian digit grouping).
///
/// Rules:
/// * Symbol is `₹` with no space (`₹680`).
/// * Grouping is Indian: last three digits, then groups of two (`₹1,25,000.50`, `₹4,82,300`).
/// * Decimals: whole-rupee amounts show 0 decimals (`₹680`); anything with paise shows exactly 2 (`₹680.50`).
///   Pass `fixedDecimals: true` to always show 2 (`₹680.00`, used in forms/totals).
/// * Negatives use a true minus sign and the sign goes before the symbol (`−₹1,250`).
///   `showPlus: true` prefixes positives with `+` (`+₹85,000`).
/// * Amounts are rounded to the nearest paisa (half away from zero). NaN/infinite render as `—`.
library;

const String rupeeSymbol = '₹';
const String minusSign = '−';

String formatInr(
  num amount, {
  bool fixedDecimals = false,
  bool showPlus = false,
}) {
  if (amount is double && !amount.isFinite) {
    return '—';
  }
  final int paise = (amount * 100).round();
  final bool negative = paise < 0;
  final int abs = paise.abs();
  final int rupees = abs ~/ 100;
  final int fraction = abs % 100;
  final String grouped = _indianGroup(rupees.toString());
  final bool showDecimals = fixedDecimals || fraction != 0;
  final String decimals =
      showDecimals ? '.${fraction.toString().padLeft(2, '0')}' : '';
  final String sign = negative && paise != 0
      ? minusSign
      : (showPlus && paise > 0 ? '+' : '');
  return '$sign$rupeeSymbol$grouped$decimals';
}

String _indianGroup(String digits) {
  if (digits.length <= 3) {
    return digits;
  }
  final String last3 = digits.substring(digits.length - 3);
  String rest = digits.substring(0, digits.length - 3);
  final List<String> parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) {
    parts.insert(0, rest);
  }
  return '${parts.join(',')},$last3';
}

/// Parses user-typed amount text ("1,250.5", "₹ 99"). Returns null when empty/invalid or when it has more
/// than 2 decimals. Never throws.
double? parseMoneyInput(String text) {
  final String cleaned =
      text.replaceAll(RegExp(r'[\s,₹]'), '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$|^\.\d{1,2}$').hasMatch(cleaned)) {
    return null;
  }
  return double.tryParse(cleaned);
}
