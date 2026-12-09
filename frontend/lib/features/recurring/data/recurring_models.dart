import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';

/// A repeating income or expense.
class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.type,
    required this.amountPaise,
    required this.categoryId,
    required this.categoryName,
    required this.frequency,
    required this.startDate,
    this.description,
    this.endDate,
    this.lastCreated,
    this.version = 0,
  });

  final String id;
  final CategoryType type;
  final int amountPaise;
  final String categoryId;
  final String categoryName;
  final String? description;
  final Frequency frequency;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime? lastCreated;
  final int version;

  /// What to show as the title: the note, else the category.
  String get title =>
      (description != null && description!.trim().isNotEmpty) ? description!.trim() : categoryName;

  /// The next entry after [today] (null when the rule has ended).
  DateTime? next(DateTime today) => nextOccurrence(
      start: startDate, frequency: frequency, after: today, end: endDate);

  static RecurringRule fromJson(Map<String, dynamic> j) => RecurringRule(
        id: j['id'] as String,
        type: CategoryType.parse(j['type'] as String),
        amountPaise: (((j['amount'] as num) * 100).round()),
        categoryId: j['categoryId'] as String,
        categoryName: (j['categoryName'] as String?) ?? 'Uncategorised',
        description: j['description'] as String?,
        frequency: Frequency.parse(j['frequency'] as String),
        startDate: utcDay(j['startDate'] as String),
        endDate: j['endDate'] == null ? null : utcDay(j['endDate'] as String),
        lastCreated: j['lastCreated'] == null ? null : utcDay(j['lastCreated'] as String),
        version: (j['version'] as num?)?.toInt() ?? 0,
      );
}

/// What one run of "add what came due" did.
class RecurringRun {
  const RecurringRun({required this.created, this.skipped = 0});

  /// Entries added to Activity.
  final int created;

  /// Rules that could not run (for example their category was archived).
  final int skipped;

  static const RecurringRun none = RecurringRun(created: 0);
}
