import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart' show maxTransactionPaise;
import 'package:spenticals/features/transactions/data/transaction_failure.dart';

enum RuleKind {
  /// A word in the note picks the category.
  keyword('KEYWORD'),

  /// An expense over an amount raises a notice.
  large('LARGE');

  const RuleKind(this.wire);

  final String wire;

  static RuleKind parse(String raw) => raw.toUpperCase() == large.wire ? large : keyword;
}

class SpendingRule {
  const SpendingRule({
    required this.id,
    required this.kind,
    this.keyword,
    this.categoryId,
    this.categoryName,
    this.categoryType,
    this.amountPaise,
  });

  final String id;
  final RuleKind kind;
  final String? keyword;
  final String? categoryId;
  final String? categoryName;
  final CategoryType? categoryType;
  final int? amountPaise;
}

class RuleDraft {
  const RuleDraft.keyword(String this.keyword, String this.categoryId)
      : kind = RuleKind.keyword,
        amountPaise = null;

  const RuleDraft.large(int this.amountPaise)
      : kind = RuleKind.large,
        keyword = null,
        categoryId = null;

  final RuleKind kind;
  final String? keyword;
  final String? categoryId;
  final int? amountPaise;
}

/// The category the first matching keyword rule picks for [note], among categories of [type].
String? suggestCategoryId(List<SpendingRule> rules, String note, CategoryType type) {
  final text = note.toLowerCase();
  if (text.trim().isEmpty) return null;
  for (final r in rules) {
    if (r.kind == RuleKind.keyword && r.categoryType == type && text.contains(r.keyword!.toLowerCase())) {
      return r.categoryId;
    }
  }
  return null;
}

/// The lowest "large expense" amount among the rules, or null when there is none.
int? largeSpendThreshold(List<SpendingRule> rules) {
  int? lowest;
  for (final r in rules) {
    final a = r.amountPaise;
    if (r.kind == RuleKind.large && a != null && (lowest == null || a < lowest)) lowest = a;
  }
  return lowest;
}

abstract class RulesRepository {
  /// Oldest first.
  Future<List<SpendingRule>> list(String groupId);
  Future<void> create(String groupId, RuleDraft draft);
  Future<void> delete(String groupId, String id);
}

class HttpRulesRepository implements RulesRepository {
  const HttpRulesRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  static SpendingRule _rule(Map<String, dynamic> j) => SpendingRule(
        id: j['id'] as String,
        kind: RuleKind.parse(j['kind'] as String),
        keyword: j['keyword'] as String?,
        categoryId: j['categoryId'] as String?,
        categoryName: j['categoryName'] as String?,
        categoryType: j['categoryType'] == null ? null : CategoryType.parse(j['categoryType']),
        amountPaise: j['amount'] == null ? null : ((j['amount'] as num) * 100).round(),
      );

  @override
  Future<List<SpendingRule>> list(String groupId) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupRules(groupId));
        final data = (r.data! as Map<String, dynamic>)['data'] as List<dynamic>;
        return [for (final j in data) _rule(j as Map<String, dynamic>)];
      });

  @override
  Future<void> create(String groupId, RuleDraft d) => _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupRules(groupId), data: <String, dynamic>{
          'kind': d.kind.wire,
          if (d.keyword != null) 'keyword': d.keyword!.trim(),
          if (d.categoryId != null) 'categoryId': d.categoryId,
          if (d.amountPaise != null) 'amount': paiseToWire(d.amountPaise!),
        });
      });

  @override
  Future<void> delete(String groupId, String id) => _run(() async {
        await _dio.delete<Object?>('${ApiEndpoints.groupRules(groupId)}/$id');
      });
}

/// Rules of one on-device profile (same checks as the server).
class LocalRulesRepository implements RulesRepository {
  LocalRulesRepository(this._db);

  final AppDatabase _db;

  Future<void> _group(String groupId) async {
    if (await _db.groupId() != groupId) throw const TransactionNotFoundFailure('Group not found');
  }

  Future<CategoryRow?> _category(String id) =>
      (_db.select(_db.categories)..where((c) => c.id.equals(id) & c.deletedAt.isNull())).getSingleOrNull();

  @override
  Future<List<SpendingRule>> list(String groupId) async {
    await _group(groupId);
    final rows = await (_db.select(_db.spendingRules)
          ..where((r) => r.groupId.equals(groupId) & r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.asc(r.createdAt), (r) => OrderingTerm.asc(const CustomExpression<int>('rowid'))]))
        .get();
    final settings = await (_db.select(_db.categorySettings)..where((s) => s.deletedAt.isNull())).get();
    final renamed = <String, String>{
      for (final s in settings)
        if (s.displayName != null) s.categoryId: s.displayName!,
    };
    final out = <SpendingRule>[];
    for (final r in rows) {
      final category = r.categoryId == null ? null : await _category(r.categoryId!);
      // The category was deleted since: the rule has nothing to pick.
      if (r.kind == RuleKind.keyword.wire && category == null) continue;
      out.add(SpendingRule(
        id: r.id,
        kind: RuleKind.parse(r.kind),
        keyword: r.keyword,
        categoryId: r.categoryId,
        categoryName: category == null ? null : renamed[category.id] ?? category.name,
        categoryType: category == null ? null : CategoryType.parse(category.type),
        amountPaise: r.amountPaise,
      ));
    }
    return out;
  }

  @override
  Future<void> create(String groupId, RuleDraft d) async {
    await _group(groupId);
    String? keyword;
    if (d.kind == RuleKind.keyword) {
      keyword = d.keyword!.trim();
      if (keyword.isEmpty || keyword.runes.length > 100) {
        throw const TransactionValidationFailure('Enter a word of up to 100 characters');
      }
      if (await _category(d.categoryId!) == null) throw const TransactionNotFoundFailure('Category not found');
    } else if (d.amountPaise! <= 0 || d.amountPaise! > maxTransactionPaise) {
      throw const TransactionValidationFailure('Enter a valid amount');
    }
    await _db.transaction(() async {
      final existing = await (_db.select(_db.spendingRules)
            ..where((r) => r.groupId.equals(groupId) & r.deletedAt.isNull()))
          .get();
      if (existing.length >= 200) throw const TransactionValidationFailure('There are too many rules');
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.spendingRules).insert(SpendingRulesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            kind: d.kind.wire,
            keyword: Value<String?>(keyword),
            categoryId: Value<String?>(d.categoryId),
            amountPaise: Value<int?>(d.amountPaise),
          ));
      await _db.logChange('rule', id, 'insert');
    });
  }

  @override
  Future<void> delete(String groupId, String id) async {
    await _group(groupId);
    await _db.transaction(() async {
      final n = await (_db.update(_db.spendingRules)
            ..where((r) => r.id.equals(id) & r.groupId.equals(groupId) & r.deletedAt.isNull()))
          .write(SpendingRulesCompanion(
              deletedAt: Value<int?>(_db.nowMs()),
              updatedAt: Value<int>(_db.nowMs()),
              dirty: const Value<bool>(true)));
      if (n == 0) throw const TransactionNotFoundFailure('Rule not found');
      await _db.logChange('rule', id, 'delete');
    });
  }
}

final Provider<RulesRepository> rulesRepositoryProvider = Provider<RulesRepository>((Ref ref) {
  if (ref.watch(dataSourceProvider) != DataSource.local) {
    return HttpRulesRepository(ref.watch(dioProvider));
  }
  final session = ref.watch(activeLocalSessionProvider);
  if (session == null) throw StateError('No local profile is unlocked');
  return LocalRulesRepository(session.database);
});
