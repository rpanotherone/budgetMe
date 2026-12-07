import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

/// FE-080 / FE-042: every master page has the shared top-left Back, even when opened directly (no stack).
void main() {
  setUpAll(loadRoboto);

  final pages = <String, Widget>{
    '/categories': const CategoriesPage(),
    '/groups': const GroupsPage(),
    '/loans': const LoansPage(),
    '/investments': const InvestmentsPage(),
    '/reports': const ReportsPage(),
    '/export': const ExportPage(),
    '/categories/:id/edit': const IconManagerPage(categoryId: 'sys-groceries'),
  };

  for (final e in pages.entries) {
    testWidgets('${e.key}: direct open shows 48dp Back that goes Home',
        (tester) async {
      await pumpAppPage(tester, e.key, e.value, size: const Size(430, 2400));
      drainOverflow(tester);
      final back = find.byTooltip('Back');
      expect(back, findsOneWidget);
      expect(tester.getSize(back).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(back).height, greaterThanOrEqualTo(48));
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });

    testWidgets('${e.key}: Back pops when pushed', (tester) async {
      final router = await pumpAppPage(tester, e.key, e.value,
          size: const Size(430, 2400));
      drainOverflow(tester);
      router.push('/profile');
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/profile'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });
  }
}
