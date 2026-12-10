import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/features/sync/data/sync_repository.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';

import '../../support/page_harness.dart';

class _Queue implements SyncRepository {
  _Queue(this.online, this.items);

  final bool online;
  List<OutboxItem> items;
  int retries = 0;

  @override
  Future<SyncState> status() async => SyncState(online: online, items: items);

  @override
  Future<void> retry() async => retries++;

  @override
  Future<void> discard(String key) async => items = items.where((i) => i.key != key).toList();
}

OutboxItem _item(String key, String label, [String? error]) => OutboxItem(
    key: key, action: OutboxAction.create, groupId: 'g', atMs: 0, label: label, error: error);

void main() {
  setUpAll(loadRoboto);

  testWidgets('offline: shows what waits, and Try again says it is kept', (tester) async {
    final queue = _Queue(false, <OutboxItem>[_item('1', 'Add Dining ₹25')]);
    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(430, 2400), overrides: [syncRepositoryProvider.overrideWithValue(queue)]);
    await tester.pump();

    expect(find.text('You are offline'), findsOneWidget);
    expect(find.text('1 change is waiting to be sent.'), findsOneWidget);
    expect(find.text('Add Dining ₹25'), findsOneWidget);
    await tester.tap(find.text('Try again now'));
    await tester.pump();
    await tester.pump();
    expect(queue.retries, 1);
    expect(find.text('Could not reach the server. Your changes are kept.'), findsOneWidget);
  });

  testWidgets('a refused change shows why and can be discarded', (tester) async {
    final queue = _Queue(true, <OutboxItem>[_item('1', 'Add Dining ₹25', 'Category not found')]);
    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(430, 2400), overrides: [syncRepositoryProvider.overrideWithValue(queue)]);
    await tester.pump();

    expect(find.text('Category not found'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Category not found'), findsNothing);
    expect(find.text('Nothing is waiting to be sent.'), findsOneWidget);
  });
}
