import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/sync/data/sync_repository.dart';

import '../../support/page_harness.dart';

class _OnlineSync implements SyncRepository {
  @override
  Future<SyncState> status() async => const SyncState(
      online: true,
      lastSynced: 'just now',
      queue: <SyncItem>[SyncItem('Edited Big Basket', 'Today', synced: true)]);
}

void main() {
  setUpAll(loadRoboto);

  testWidgets('Sync (v2): banner, waiting ring, queue, Wi-Fi switch, Try again',
      (tester) async {
    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('You are offline'), findsOneWidget); // banner kept
    expect(find.text('Changes are saved on this phone.'), findsOneWidget);
    expect(find.text('changes waiting to sync'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Last synced today at 8:42 am'), findsOneWidget);
    expect(find.text('Added Uber −₹450'), findsOneWidget);
    expect(find.text('Waiting'), findsNWidgets(3));
    expect(find.text('Synced'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Sync only on Wi-Fi')), findsWidgets);
    await tester.tap(find.text('Try again now'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Still offline. Changes stay on this phone.'),
        findsOneWidget);
  });

  testWidgets('R3-6: Try again message follows the sync state (online)',
      (tester) async {
    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(430, 2400),
        overrides: [syncRepositoryProvider.overrideWithValue(_OnlineSync())]);
    drainOverflow(tester);
    await tester.tap(find.text('Try again now'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Still offline'), findsNothing);
    expect(find.text('All changes synced.'), findsOneWidget);
  });
}
