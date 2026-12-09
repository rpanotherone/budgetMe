import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/splits/data/splits_repository.dart';

final AutoDisposeFutureProviderFamily<SplitOverview, String> splitsProvider = FutureProvider.autoDispose
    .family<SplitOverview, String>((ref, groupId) => ref.watch(splitsRepositoryProvider).overview(groupId));
