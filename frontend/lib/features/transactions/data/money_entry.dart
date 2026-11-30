import 'package:budgetme/features/categories/data/mock_categories.dart';

/// One row of the MOCK recent list on Home (Home is not wired to the Transactions API yet; the Activity and Add
/// expense screens use `Transaction` from `transaction_models.dart`). [amount] is always positive; the sign is
/// derived from [type].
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
