import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/recurring/data/local_recurring_repository.dart';
import 'package:spenticals/features/recurring/presentation/pages/recurring_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/local_db.dart';

class _Session extends ActiveLocalSession {
  _Session(this.s);
  final LocalSession s;
  @override
  LocalSession? build() => s;
}

void main() {
  testWidgets('lists a rule, then stops it', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = await LocalHarness.create(clock: () => DateTime(2026, 11, 15, 10));
    addTearDown(h.close);
    final cat = h.sys('expense.groceries');
    final scope = ProviderScope(
      overrides: [
        dataSourceProvider.overrideWithValue(DataSource.local),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 15, 10)),
        activeLocalSessionProvider.overrideWith(() => _Session(h.session)),
      ],
      child: Consumer(builder: (context, ref, _) {
        return MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: GoRouter(routes: [
            GoRoute(path: '/', builder: (c, s) => const RecurringPage()),
            GoRoute(path: '/recurring/new', builder: (c, s) => const Text('form')),
          ]),
        );
      }),
    );
    await tester.runAsync(() async {
      final repo = LocalRecurringRepository(h.db, h.transactions);
      await repo.create(h.group,
          type: CategoryType.expense,
          amountPaise: 150000,
          categoryId: cat,
          frequency: Frequency.monthly,
          startDate: DateTime(2026, 11, 1),
          description: 'Rent');
    });
    await tester.pumpWidget(scope);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.text('Rent'), findsOneWidget);
    expect(find.textContaining('Every month'), findsOneWidget);
    expect(find.textContaining('Next 1 Dec 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop Rent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.text('Nothing repeats yet'), findsOneWidget);
  });
}
