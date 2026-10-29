import 'package:budgetme/features/categories/data/mock_categories.dart';

enum RecurrenceFrequency {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly');

  const RecurrenceFrequency(this.label);
  final String label;
}

/// One row of the single Expense table (type INCOME / EXPENSE). [amount] is always positive; the sign is derived
/// from [type].
class MoneyEntry {
  const MoneyEntry({
    required this.id,
    required this.title,
    required this.category,
    required this.type,
    required this.amount,
    required this.date,
    this.meta,
  });

  final String id;
  final String title;
  final MockCategory category;
  final MoneyEntryType type;
  final double amount;
  final DateTime date;
  final String? meta;

  double get signedAmount => type == MoneyEntryType.income ? amount : -amount;
}

/// What the Add Expense form produces. Local only; handed to an `ExpenseDraftSink`.
class ExpenseDraft {
  const ExpenseDraft({
    required this.type,
    required this.amount,
    required this.category,
    required this.date,
    required this.plan,
    this.note,
    this.recurring = false,
    this.frequency,
    this.receiptAttached = false,
  });

  final MoneyEntryType type;
  final double amount;
  final MockCategory category;
  final DateTime date;
  final MockPlan plan;
  final String? note;
  final bool recurring;
  final RecurrenceFrequency? frequency;
  final bool receiptAttached;
}
