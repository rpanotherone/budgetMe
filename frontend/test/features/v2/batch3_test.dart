import 'package:budgetme/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:budgetme/features/categories/presentation/pages/categories_page.dart';
import 'package:budgetme/features/sync/presentation/pages/sync_status_page.dart';
import 'package:budgetme/features/exports/presentation/pages/export_page.dart';
import 'package:budgetme/features/investments/presentation/pages/investments_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budgetme/features/sync/data/sync_repository.dart';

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

  testWidgets('Investments (v2): portfolio card and holdings from repository',
      (tester) async {
    await pumpAppPage(tester, '/investments', const InvestmentsPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Current value'), findsOneWidget);
    expect(find.text('₹1,24,800'), findsOneWidget);
    expect(find.text('+₹14,300 (12.9%) overall'), findsOneWidget);
    for (final t in <String>['Mutual funds', 'PPF', 'Stocks', 'Fixed deposit']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('−2.4%'), findsOneWidget);
    expect(find.text('SIPs this month'), findsOneWidget);
    // R3-5: SIP total = sum of the SIPs shown (Mutual funds ₹6,000/month).
    expect(find.text('₹6,000'), findsOneWidget);
    expect(find.text('₹8,000'), findsNothing);
    // cleanup: allocation and return derive from the same portfolio
    expect(find.text('Overall return'), findsOneWidget);
    expect(find.text('+12.9%'), findsOneWidget);
    expect(find.text('48%'), findsOneWidget); // Mutual funds of ₹1,24,800
    expect(find.text('XIRR overall'), findsNothing);
    expect(find.text('Reliance Ind.'), findsNothing); // hard-coded rows gone
  });

  testWidgets('Export (v2): ranges, three formats, include list, summary, Download',
      (tester) async {
    await pumpAppPage(tester, '/export', const ExportPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    for (final t in <String>['This month', 'Last 3 months', 'Custom…']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    for (final t in <String>['Expenses', 'Group splits', 'Receipt links']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('142 transactions · about 48 KB'), findsOneWidget);
    expect(find.text('Download Excel'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('This month'));
    await tester.pumpAndSettle();
    expect(find.text('48 transactions · about 16 KB'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('PDF format'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download PDF'));
    await tester.pump();
    expect(find.text('PDF export prepared (preview only)'), findsOneWidget);
  });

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

  testWidgets('Categories (v2): Default tags, edit entry, footnote', (tester) async {
    final router = await pumpAppPage(tester, '/categories', const CategoriesPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Default'), findsNWidgets(3));
    expect(find.textContaining('can be renamed or hidden, not deleted'),
        findsOneWidget);
    await tester.tap(find.byTooltip('Edit Transport'));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/icon-manager'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('Icon manager (v2): 18 icons, Colour/Icon sections, Use this icon',
      (tester) async {
    await pumpAppPage(tester, '/icon-manager', const IconManagerPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Edit category'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Icon 18')), findsOneWidget);
    expect(find.text('COLOUR'), findsOneWidget);
    expect(find.text('ICON'), findsOneWidget);
    await tester.tap(find.text('Use this icon'));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/categories'), findsOneWidget); // deep link: no stack
  });
}
