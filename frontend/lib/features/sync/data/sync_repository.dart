import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/offline/offline_providers.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/features/transactions/data/syncing_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// What the "Sync" screen shows.
class SyncState {
  const SyncState({required this.online, required this.items});

  /// False after the last request could not reach the server.
  final bool online;

  /// Changes not on the server yet, oldest first, including the ones it refused.
  final List<OutboxItem> items;

  List<OutboxItem> get waiting => items.where((i) => i.error == null).toList();
  List<OutboxItem> get refused => items.where((i) => i.error != null).toList();
}

abstract class SyncRepository {
  Future<SyncState> status();

  /// Sends what is waiting.
  Future<void> retry();

  /// Gives up on one change.
  Future<void> discard(String key);
}

/// An online profile: the queue behind its transactions. Other profiles have nothing to sync.
class _QueueSyncRepository implements SyncRepository {
  const _QueueSyncRepository(this._ref);

  final Ref _ref;

  Outbox? get _outbox {
    final scope = _ref.read(activeOnlineSessionProvider)?.profileId;
    return scope == null
        ? null
        : Outbox(_ref.read(offlineCacheProvider), scope,
            onChanged: () => _ref.read(outboxRevisionProvider.notifier).state++);
  }

  @override
  Future<SyncState> status() async => SyncState(
        online: _ref.read(serverReachableProvider),
        items: await _outbox?.items() ?? const <OutboxItem>[],
      );

  @override
  Future<void> retry() async {
    final transactions = _ref.read(transactionsRepositoryProvider);
    if (transactions is SyncingTransactionsRepository) await transactions.flush();
  }

  @override
  Future<void> discard(String key) async => _outbox?.remove(key);
}

final Provider<SyncRepository> syncRepositoryProvider = Provider<SyncRepository>(_QueueSyncRepository.new);

final AutoDisposeFutureProvider<SyncState> syncStateProvider = FutureProvider.autoDispose<SyncState>((ref) {
  ref.watch(serverReachableProvider);
  ref.watch(outboxRevisionProvider);
  return ref.watch(syncRepositoryProvider).status();
});
