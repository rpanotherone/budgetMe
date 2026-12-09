import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';

final AutoDisposeFutureProvider<Portfolio> portfolioProvider = FutureProvider.autoDispose<Portfolio>((ref) async {
  final group = await ref.watch(currentGroupProvider.future);
  return Portfolio(await ref.watch(investmentsRepositoryProvider).list(group.id));
});
