import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/splits/data/splits_repository.dart';
import 'package:spenticals/features/splits/presentation/pages/split_form_page.dart';
import 'package:spenticals/features/splits/presentation/pages/splits_page.dart';

import '../../support/page_harness.dart';
import '../../support/splits_fakes.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('balances, who should pay whom and the history, on a narrow screen', (tester) async {
    await pumpAppPage(tester, '/splits', const SplitsPage(groupId: 'g-flat'),
        size: const Size(320, 1600), overrides: splitsOverrides());
    expect(drainOverflow(tester), 0);
    expect(find.textContaining('gets back'), findsOneWidget);
    expect(find.textContaining('owes'), findsOneWidget);
    expect(find.textContaining('Dinner at the beach shack'), findsOneWidget);
    expect(find.textContaining('paid You'), findsOneWidget);
  });

  testWidgets('an equal split sends everyone ticked; wrong exact amounts are refused', (tester) async {
    final repo = FakeSplitsRepository();
    await pumpAppPage(tester, '/splits/new', const SplitFormPage(groupId: 'g-business'),
        size: const Size(430, 2400), overrides: splitsOverrides(repo));
    final people = find.byType(CheckboxListTile).evaluate().length;
    expect(people, greaterThan(1));
    await tester.enterText(find.byType(TextField).at(0), 'Cab');
    await tester.enterText(find.byType(TextField).at(1), '900');

    await tester.tap(find.text('Equally'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('By amount').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('must add up'), findsOneWidget);
    expect(repo.added, isEmpty);

    await tester.tap(find.text('By amount'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equally').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.added.single.paise, 90000);
    expect(repo.added.single.mode, SplitMode.equal);
    expect(repo.added.single.shares.length, people);
  });
}
