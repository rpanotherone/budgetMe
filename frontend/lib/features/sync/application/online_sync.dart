import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/offline/offline_providers.dart';
import 'package:spenticals/core/push/push_service.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/notifications/data/notification_settings_repository.dart';
import 'package:spenticals/features/sync/data/sync_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// The background work of an open online profile: send what is waiting when it opens, when the app comes back and
/// when the server is reachable again; keep what Add expense needs on the phone; register for push messages.
class OnlineSync extends ConsumerStatefulWidget {
  const OnlineSync({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OnlineSync> createState() => _OnlineSyncState();
}

class _OnlineSyncState extends ConsumerState<OnlineSync> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: _send);
  StreamSubscription<String>? _tokens;

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tokens?.cancel();
    super.dispose();
  }

  bool get _online => ref.read(activeOnlineSessionProvider) != null;

  Future<void> _send() async {
    if (!_online) return;
    try {
      await ref.read(syncRepositoryProvider).retry();
    } catch (_) {
      // Tried again at the next chance.
    }
  }

  Future<void> _opened() async {
    await _send();
    try {
      // Loaded once so they can be shown without a connection.
      final groups = await ref.read(groupsRepositoryProvider).list();
      for (final g in groups.where((g) => g.isPersonal)) {
        await ref.read(categoriesRepositoryProvider).list(g.id);
        await ref.read(transactionsRepositoryProvider).list(g.id, TransactionFilters.none);
      }
    } catch (_) {
      // Offline already: what was saved earlier is used.
    }
    await _registerPush();
  }

  Future<void> _registerPush() async {
    final push = ref.read(pushServiceProvider);
    if (!push.available || !_online) return;
    try {
      final repository = ref.read(notificationSettingsRepositoryProvider);
      final settings = await repository.get();
      if (!settings.pushAvailable || !settings.pushEnabled) return;
      final token = await push.token(ask: true);
      if (token != null) await repository.registerDevice(token, push.platform);
      await _tokens?.cancel();
      _tokens = push.tokenChanges.listen((t) {
        if (_online) {
          ref.read(notificationSettingsRepositoryProvider).registerDevice(t, push.platform).ignore();
        }
      });
    } catch (_) {
      // Registered at the next start.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeOnlineSessionProvider.select((s) => s?.profileId), (_, profileId) {
      if (profileId != null) Future<void>.microtask(_opened);
    });
    ref.listen(serverReachableProvider, (before, now) {
      if (before == false && now) _send();
    });
    return widget.child;
  }
}
