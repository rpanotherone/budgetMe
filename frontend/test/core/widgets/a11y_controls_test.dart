import 'package:spenticals/core/widgets/brand/bm_logo.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/notifications_fakes.dart';
import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('FE-055: the logo is one image named Spenticals', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAppPage(tester, '/home', const Scaffold(body: BmLogo()));
    final node = tester.getSemantics(find.byType(BmLogo));
    expect(node.label, 'Spenticals');
    expect(node.getSemanticsData().flagsCollection.isImage, isTrue);
    expect(find.bySemanticsLabel('Budget'),
        findsNothing); // wordmark text is not read separately
    handle.dispose();
  });

  testWidgets('FE-046: bottom nav items are buttons, >= 44 dp, named',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(360, 740));
    drainOverflow(tester);
    for (final d in bmNavDestinations) {
      final name = d.spokenLabel ?? d.label;
      final finder = find.bySemanticsLabel(name);
      expect(finder, findsWidgets, reason: name);
      final node = tester.getSemantics(finder.last);
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue,
          reason: '$name should be announced as a button');
      expect(node.rect.height, greaterThanOrEqualTo(44), reason: name);
      expect(node.rect.width, greaterThanOrEqualTo(44), reason: name);
    }
    handle.dispose();
  });

  group('FE-042: one top-left Back/Close control on every non-tab screen', () {
    Future<void> expectTopLeft(
      WidgetTester tester,
      Widget page,
      String path,
      String tooltip, {
      bool pushed = true,
    }) async {
      await pumpAppPage(tester, path, page, size: const Size(390, 844));
      drainOverflow(tester);
      final back = find.byTooltip(tooltip);
      expect(back, findsOneWidget, reason: path);
      final rect = tester.getRect(back);
      expect(rect.left, lessThan(60), reason: '$path control is top-left');
      expect(rect.top, lessThan(140), reason: '$path control is at the top');
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
    }

    testWidgets('OTP', (tester) async {
      await pumpAppPage(tester, '/otp', const OtpPage(),
          size: const Size(390, 844));
      expect(find.byTooltip('Back'), findsOneWidget);
      final r = tester.getRect(find.byTooltip('Back'));
      expect(r.left, lessThan(60));
      expect(r.shortestSide, greaterThanOrEqualTo(48));
    });

    testWidgets('Add expense uses Close', (tester) async {
      await expectTopLeft(
          tester, const AddExpensePage(), '/add-expense', 'Close');
    });

    testWidgets('FE-061: Back is visible and works when deep-linked (no stack)',
        (tester) async {
      for (final e in <String, Widget>{
        '/notifications': const NotificationsPage(),
        '/sync-status': const SyncStatusPage(),
      }.entries) {
        final router = GoRouter(
          initialLocation: e.key,
          routes: <RouteBase>[
            GoRoute(
                path: '/home',
                builder: (_, __) => const Scaffold(body: Text('HOME'))),
            GoRoute(path: e.key, builder: (_, __) => e.value),
          ],
        );
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
            ProviderScope(overrides: notificationsOverrides(), child: MaterialApp.router(routerConfig: router)));
        await tester.pumpAndSettle();
        drainOverflow(tester);
        final back = find.byTooltip('Back');
        expect(back, findsOneWidget, reason: e.key);
        expect(tester.getRect(back).shortestSide, greaterThanOrEqualTo(48));
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget, reason: e.key);
      }
    });

    testWidgets('Notifications and Sync status show Back when pushed',
        (tester) async {
      for (final e in <String, Widget>{
        '/notifications': const NotificationsPage(),
        '/sync-status': const SyncStatusPage(),
        '/export': const ExportPage(),
      }.entries) {
        final router = GoRouter(
          initialLocation: '/home',
          routes: <RouteBase>[
            GoRoute(
                path: '/home',
                builder: (_, __) => const Scaffold(body: Text('HOME'))),
            GoRoute(path: e.key, builder: (_, __) => e.value),
          ],
        );
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
            ProviderScope(overrides: notificationsOverrides(), child: MaterialApp.router(routerConfig: router)));
        await tester.pumpAndSettle();
        router.push(e.key);
        await tester.pumpAndSettle();
        drainOverflow(tester);
        final back = find.byTooltip('Back');
        expect(back, findsOneWidget, reason: e.key);
        final r = tester.getRect(back);
        expect(r.left, lessThan(60), reason: e.key);
        expect(r.shortestSide, greaterThanOrEqualTo(48), reason: e.key);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget,
            reason: '${e.key} back returns');
      }
    });
  });
}
