import 'package:drift/drift.dart';
import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/recurring/data/recurring_models.dart';
import 'package:spenticals/features/recurring/data/recurring_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';

/// Recurring rules of one on-device profile.
class LocalRecurringRepository implements RecurringRepository {
  LocalRecurringRepository(this._db, this._txns);

  final AppDatabase _db;
  final LocalTransactionsRepository _txns;

  Future<void> _group(String groupId) async {
    if (await _db.groupId() != groupId) {
      throw const TransactionNotFoundFailure('Group not found');
    }
  }

  RecurringRule _model(RecurringRuleRow r, CategoryScope scope) => RecurringRule(
        id: r.id,
        type: CategoryType.parse(r.type),
        amountPaise: r.amountPaise,
        categoryId: r.categoryId,
        categoryName: scope.find(r.categoryId)?.name ?? 'Uncategorised',
        description: r.description,
        frequency: Frequency.parse(r.frequency),
        startDate: utcDay(r.startDate),
        endDate: r.endDate == null ? null : utcDay(r.endDate!),
        lastCreated: r.lastCreated == null ? null : utcDay(r.lastCreated!),
        version: r.version,
      );

  Future<List<RecurringRuleRow>> _rows(String groupId) => (_db.select(_db.recurringRules)
        ..where((t) => t.groupId.equals(groupId) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.startDate), (t) => OrderingTerm.asc(t.id)]))
      .get();

  @override
  Future<List<RecurringRule>> list(String groupId) async {
    await _group(groupId);
    final scope = await CategoryScope.load(_db);
    return [for (final r in await _rows(groupId)) _model(r, scope)];
  }

  @override
  Future<RecurringRule> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required Frequency frequency,
    required DateTime startDate,
    DateTime? endDate,
    String? description,
  }) async {
    await _group(groupId);
    if (amountPaise <= 0 || amountPaise > maxTransactionPaise) {
      throw const TransactionValidationFailure('amount must be more than 0');
    }
    final start = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final end = endDate == null ? null : DateTime.utc(endDate.year, endDate.month, endDate.day);
    if (end != null && end.isBefore(start)) {
      throw const TransactionValidationFailure('end date must not be before the start date');
    }
    if (start.isBefore(DateTime.utc(2000))) {
      throw const TransactionValidationFailure('start date must not be before 2000-01-01');
    }
    final note = description?.trim();
    if (note != null && note.runes.length > maxDescriptionLength) {
      throw const TransactionValidationFailure('description is too long');
    }
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = scope.find(categoryId);
      if (c == null) throw const TransactionNotFoundFailure('Category not found');
      if (c.row.type != type.apiValue) {
        throw TransactionValidationFailure(type == CategoryType.expense
            ? 'An expense needs an EXPENSE category'
            : 'An income needs an INCOME category');
      }
      if (c.archived || scope.isHiddenDeep(c)) {
        throw const TransactionConflictFailure('This category cannot be used');
      }
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.recurringRules).insert(RecurringRulesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            type: type.apiValue,
            amountPaise: amountPaise,
            categoryId: c.id,
            description: Value<String?>(note == null || note.isEmpty ? null : note),
            frequency: frequency.wire,
            startDate: dayText(start),
            endDate: Value<String?>(end == null ? null : dayText(end)),
          ));
      await _db.logChange('recurring_rule', id, 'insert');
      final row = await (_db.select(_db.recurringRules)..where((t) => t.id.equals(id))).getSingle();
      return _model(row, scope);
    });
  }

  @override
  Future<void> delete(String groupId, String id) async {
    await _group(groupId);
    await _db.transaction(() async {
      final now = _db.nowMs();
      final n = await (_db.update(_db.recurringRules)
            ..where((t) => t.id.equals(id) & t.groupId.equals(groupId) & t.deletedAt.isNull()))
          .write(RecurringRulesCompanion(
        deletedAt: Value<int?>(now),
        updatedAt: Value<int>(now),
        dirty: const Value<bool>(true),
      ));
      if (n == 0) throw const TransactionNotFoundFailure('Recurring item not found');
      await _db.logChange('recurring_rule', id, 'delete');
    });
  }

  @override
  Future<RecurringRun> processDue(String groupId) async {
    await _group(groupId);
    final clockNow = _db.clock();
    final today = DateTime.utc(clockNow.year, clockNow.month, clockNow.day);
    var created = 0;
    var skipped = 0;
    for (final rule in await _rows(groupId)) {
      final due = dueOccurrences(
        start: utcDay(rule.startDate),
        frequency: Frequency.parse(rule.frequency),
        today: today,
        lastCreated: rule.lastCreated == null ? null : utcDay(rule.lastCreated!),
        end: rule.endDate == null ? null : utcDay(rule.endDate!),
      );
      if (due.isEmpty) continue;
      try {
        // All of one rule's catch-up entries and its new "last created" day are saved together or not at all.
        await _db.transaction(() async {
          for (final day in due) {
            await _txns.createDated(groupId,
                type: CategoryType.parse(rule.type),
                amountPaise: rule.amountPaise,
                categoryId: rule.categoryId,
                date: DateTime(day.year, day.month, day.day),
                description: rule.description,
                recurringRuleId: rule.id);
          }
          final now = _db.nowMs();
          await (_db.update(_db.recurringRules)..where((t) => t.id.equals(rule.id))).write(
            RecurringRulesCompanion(
              lastCreated: Value<String?>(dayText(due.last)),
              updatedAt: Value<int>(now),
              version: Value<int>(rule.version + 1),
              dirty: const Value<bool>(true),
            ),
          );
          await _db.logChange('recurring_rule', rule.id, 'update');
        });
        created += due.length;
      } on TransactionFailure {
        skipped++;
      }
    }
    return RecurringRun(created: created, skipped: skipped);
  }
}
