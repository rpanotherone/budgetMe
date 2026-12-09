import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spenticals/features/home/application/home_layout.dart';
import 'package:spenticals/features/home/presentation/pages/home_layout_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  test('the layout survives a round trip and a newer section is appended', () {
    final moved = const HomeLayout().move(HomeSection.recent, -3).toggle(HomeSection.alerts);
    final back = HomeLayout.decode(moved.encode());
    expect(back.order, moved.order);
    expect(back.visible, <HomeSection>[HomeSection.recent, HomeSection.quickActions, HomeSection.topCategories]);
    expect(HomeLayout.decode(<String>['-recent', 'gone']).order.length, HomeSection.values.length);
  });

  testWidgets('a hidden section leaves Home, and the choice is kept', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpAppPage(tester, '/home-layout', const HomeLayoutPage(), size: const Size(320, 900));
    expect(drainOverflow(tester), 0);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    final stored = (await SharedPreferences.getInstance()).getKeys().single;
    expect((await SharedPreferences.getInstance()).getStringList(stored), contains('-recent'));

    await pumpAppPage(tester, '/home', const HomePage(), size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Recent Transactions'), findsNothing);
    expect(find.text('Top Categories'), findsOneWidget);
  });
}
