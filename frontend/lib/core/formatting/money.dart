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
  final String sign =
      negative && paise != 0 ? minusSign : (showPlus && paise > 0 ? '+' : '');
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
  final String cleaned = text.replaceAll(RegExp(r'[\s,₹]'), '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$|^\.\d{1,2}$').hasMatch(cleaned)) {
    return null;
  }
  return double.tryParse(cleaned);
}

// ---------------------------------------------------------------------------------------------------------------
// Exact money: integer paise (1 rupee = 100 paise). Totals, sums, percentages and status checks of the Plans and
// Budget module use ONLY these helpers, never double arithmetic. A double only appears at the JSON boundary.
// ---------------------------------------------------------------------------------------------------------------

/// Largest paise value the app handles (10 crore rupees, the plan total cap). Far below 2^53, so parsing a JSON
/// number with two decimals back to paise is exact.
const int maxPlanTotalPaise = 100000000 * 100;

/// [formatInr] for an exact paise amount (no floating point involved).
String formatPaise(
  int paise, {
  bool fixedDecimals = false,
  bool showPlus = false,
}) {
  final bool negative = paise < 0;
  final int abs = paise.abs();
  final String grouped = _indianGroup((abs ~/ 100).toString());
  final int fraction = abs % 100;
  final bool showDecimals = fixedDecimals || fraction != 0;
  final String decimals =
      showDecimals ? '.${fraction.toString().padLeft(2, '0')}' : '';
  final String sign =
      negative ? minusSign : (showPlus && paise > 0 ? '+' : '');
  return '$sign$rupeeSymbol$grouped$decimals';
}

/// Exact paise from a decimal string such as `"1500.00"`, `"1,250.5"`, `"₹ 99"` or `".5"`. Null when empty,
/// negative, not a number or with more than 2 decimals. Never throws.
int? parsePaise(String text) {
  final String cleaned = text.replaceAll(RegExp(r'[\s,₹]'), '');
  final RegExp pattern = RegExp(r'^(\d*)(?:\.(\d{1,2}))?$');
  final Match? m = pattern.firstMatch(cleaned);
  if (m == null) return null;
  final String whole = m.group(1) ?? '';
  final String frac = (m.group(2) ?? '').padRight(2, '0');
  if (whole.isEmpty && m.group(2) == null) return null;
  if (whole.length > 12) return null;
  return (int.tryParse(whole.isEmpty ? '0' : whole) ?? 0) * 100 +
      int.parse(frac.isEmpty ? '00' : frac);
}

/// Paise from a value of the JSON wire: a decimal number (`1500.0`, `799.99`, `12`) or a decimal string. A JSON
/// number with at most two decimals maps back to the exact paise because `round()` removes the binary error.
/// Null when [value] is null or not a number.
int? paiseFromWire(Object? value) {
  if (value is int) return value * 100;
  if (value is double) {
    if (!value.isFinite) return null;
    return (value * 100).round();
  }
  if (value is String) return parsePaise(value);
  return null;
}

/// The JSON number to send for [paise]: `paise / 100`. Dart prints the shortest decimal that parses back to the
/// same double, so `79999` is sent as `799.99` (never `799.9899999`).
num paiseToWire(int paise) => paise % 100 == 0 ? paise ~/ 100 : paise / 100;

/// Plain editable text for a form field: `12500`, `12500.5`, `799.99` (no symbol or grouping).
String paiseToInputText(int paise) {
  final int whole = paise ~/ 100;
  final int frac = paise % 100;
  if (frac == 0) return '$whole';
  return '$whole.${frac.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '')}';
}

/// `numerator / denominator * 100`, rounded half up, using integers only. [denominator] must be positive.
int percentOf(int numerator, int denominator) {
  if (denominator <= 0) return 0;
  return (numerator * 100 * 2 + denominator) ~/ (denominator * 2);
}
