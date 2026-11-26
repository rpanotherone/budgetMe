import 'package:flutter_riverpod/flutter_riverpod.dart';

/// v2 sync queue (design/v2/Sync). The real offline queue is not built yet; the mock serves design data and
/// "Try again now" only re-reads it.
class SyncItem {
  const SyncItem(this.title, this.when, {required this.synced});

  final String title;
  final String when;
  final bool synced;
}

class SyncState {
  const SyncState({
    required this.online,
    required this.lastSynced,
    required this.queue,
  });

  final bool online;
  final String lastSynced;
  final List<SyncItem> queue;

  int get waiting => queue.where((q) => !q.synced).length;
}

abstract class SyncRepository {
  Future<SyncState> status();
}

class MockSyncRepository implements SyncRepository {
  const MockSyncRepository();

  @override
  Future<SyncState> status() async => const SyncState(
        online: false,
        lastSynced: 'today at 8:42 am',
        queue: <SyncItem>[
          SyncItem('Added Uber −₹450', 'Today 9:10 am', synced: false),
          SyncItem('Edited Big Basket', 'Today 9:02 am', synced: false),
          SyncItem('New rule: Weekend cap', 'Today 8:55 am', synced: false),
          SyncItem('Budget plan November', 'Yesterday', synced: true),
        ],
      );
}

final Provider<SyncRepository> syncRepositoryProvider =
    Provider<SyncRepository>((ref) => const MockSyncRepository());

final FutureProvider<SyncState> syncStateProvider = FutureProvider<SyncState>(
    (ref) => ref.watch(syncRepositoryProvider).status());
