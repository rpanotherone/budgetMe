import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('FE-062: Keep mine / Use server are >= 44 dp', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(390, 844));
    drainOverflow(tester);
    for (final name in <String>['Keep mine', 'Use server']) {
      final f = find.text(name);
      await tester.ensureVisible(f);
      await tester.pump();
      final r = tester.getRect(find.ancestor(
          of: f, matching: find.byType(TextButton)));
      expect(r.height, greaterThanOrEqualTo(44), reason: name);
      final node = tester.getSemantics(find.bySemanticsLabel(name).last);
      expect(node.rect.height, greaterThanOrEqualTo(44), reason: name);
    }
    handle.dispose();
  });

  testWidgets('FE-062: Save Category is >= 44 dp', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAppPage(tester, '/categories', const CategoriesPage(),
        size: const Size(390, 844));
    drainOverflow(tester);
    await tester.tap(find.byTooltip('Add category'));
    await tester.pump();
    final f = find.text('Save Category');
    await tester.ensureVisible(f);
    await tester.pump();
    final node = tester.getSemantics(find.bySemanticsLabel('Save Category').last);
    expect(node.rect.height, greaterThanOrEqualTo(44));
    handle.dispose();
  });

  testWidgets('FE-070: Home scroll region is focusable and arrow keys scroll',
      (tester) async {
    await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(390, 600));
    drainOverflow(tester);
    final scrollable = tester.state<ScrollableState>(find.descendant(
        of: find.byType(SingleChildScrollView), matching: find.byType(Scrollable)).first);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    final before = scrollable.position.pixels;
    // Tab through the page until the scroll region has focus; arrow keys then scroll it.
    for (var i = 0; i < 20 && scrollable.position.pixels == before; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(scrollable.position.pixels, greaterThan(before));
  });
}
