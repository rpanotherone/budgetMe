import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/offline/offline_cache.dart';

final Provider<OfflineCache> offlineCacheProvider = Provider<OfflineCache>((ref) => const OfflineCache());

/// False after a request could not reach the server, true again after one did.
final StateProvider<bool> serverReachableProvider = StateProvider<bool>((ref) => true);

/// Bumped whenever the queue of waiting changes changes, so screens that show it read it again.
final StateProvider<int> outboxRevisionProvider = StateProvider<int>((ref) => 0);
