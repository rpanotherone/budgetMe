import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';

final AutoDisposeFutureProvider<List<SpendingRule>> rulesProvider =
    FutureProvider.autoDispose<List<SpendingRule>>((ref) async {
  final group = await ref.watch(currentGroupProvider.future);
  return ref.watch(rulesRepositoryProvider).list(group.id);
});
