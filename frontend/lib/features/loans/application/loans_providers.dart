import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';

final AutoDisposeFutureProvider<List<Loan>> loansProvider = FutureProvider.autoDispose<List<Loan>>((ref) async {
  final group = await ref.watch(currentGroupProvider.future);
  return ref.watch(loansRepositoryProvider).list(group.id);
});
