import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/recurring/data/recurring_models.dart';

abstract class RecurringRepository {
  Future<List<RecurringRule>> list(String groupId);

  Future<RecurringRule> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required Frequency frequency,
    required DateTime startDate,
    DateTime? endDate,
    String? description,
  });

  /// Stops the rule. Entries it already created stay.
  Future<void> delete(String groupId, String id);

  /// Adds every entry that came due up to today, once each. Safe to call as often as you like.
  Future<RecurringRun> processDue(String groupId);
}
