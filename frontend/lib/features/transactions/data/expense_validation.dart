import 'package:spenticals/core/formatting/money.dart';

/// Largest amount accepted by the form: just under 10 crore.
const double maxExpenseAmount = 99999999.99;
const int maxNoteLength = 200;

/// Returns an inline error for the amount text, or null when valid.
String? validateAmount(String? text) {
  final raw = (text ?? '').trim();
  if (raw.isEmpty) return 'Enter an amount';
  final cleaned = raw.replaceAll(RegExp(r'[\s,₹]'), '');
  if (cleaned.startsWith('-')) return 'Amount must be greater than 0';
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(cleaned)) {
    return 'Enter a valid amount';
  }
  final dot = cleaned.indexOf('.');
  if (dot >= 0 && cleaned.length - dot - 1 > 2) {
    return 'Use at most 2 decimal places';
  }
  final value = parseMoneyInput(cleaned.endsWith('.')
      ? cleaned.substring(0, cleaned.length - 1)
      : cleaned);
  if (value == null) return 'Enter a valid amount';
  if (value <= 0) return 'Amount must be greater than 0';
  if (value > maxExpenseAmount) return 'Amount is too large';
  return null;
}

String? validateNote(String? text) {
  if ((text ?? '').length > maxNoteLength) {
    return 'Note must be at most $maxNoteLength characters';
  }
  return null;
}
