import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';

class FakeRulesRepository implements RulesRepository {
  @override
  Future<List<SpendingRule>> list(String groupId) async => const <SpendingRule>[
        SpendingRule(
            id: 'r1',
            kind: RuleKind.keyword,
            keyword: 'swiggy',
            categoryId: 'sys-dining',
            categoryName: 'Dining',
            categoryType: CategoryType.expense),
        SpendingRule(id: 'r2', kind: RuleKind.large, amountPaise: 500000),
      ];

  @override
  Future<void> create(String groupId, RuleDraft draft) async {}
  @override
  Future<void> delete(String groupId, String id) async {}
}

List<Override> rulesOverrides() => <Override>[rulesRepositoryProvider.overrideWithValue(FakeRulesRepository())];
