import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/exports/data/export_repository.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/reports/data/reports_repository.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';

import '../../support/local_db.dart';

class _Session extends ActiveLocalSession {
  _Session(this.s);
  final LocalSession s;
  @override
  LocalSession? build() => s;
}

Future<LocalHarness> _seeded() async {
  final h = await LocalHarness.create();
  Future<void> add(CategoryType type, String key, int paise, DateTime day, [String? note]) =>
      h.transactions.create(h.group, type: type, amountPaise: paise, categoryId: h.sys(key), date: day, description: note);
  await add(CategoryType.expense, 'expense.groceries.milk_dairy', 30000, DateTime(2026, 11, 2), '=SUM(A1)');
  await add(CategoryType.expense, 'expense.groceries', 20000, DateTime(2026, 11, 3), 'veg, fruit');
  await add(CategoryType.expense, 'expense.dining', 10000, DateTime(2026, 11, 4));
  await add(CategoryType.expense, 'expense.dining', 40000, DateTime(2026, 10, 9));
  await add(CategoryType.income, 'income.salary', 500000, DateTime(2026, 11, 1));
  return h;
}

void main() {
  test('month report rolls sub-categories into their parent and compares with last month', () async {
    final h = await _seeded();
    addTearDown(h.close);
    final r = await buildMonthReport(
        groupId: h.group, month: DateTime(2026, 11), transactions: h.transactions, categories: h.categories);
    expect(r.months, hasLength(6));
    expect((r.current.spentPaise, r.current.incomePaise, r.savedPaise), (60000, 500000, 440000));
    expect(r.previous.spentPaise, 40000);
    expect(r.changePercent, 50);
    expect(r.categories.map((c) => c.paise), [50000, 10000]);
  });

  test('CSV is escaped, safe from formulas and oldest first', () async {
    final h = await _seeded();
    addTearDown(h.close);
    final (from, to) = exportRange(0, DateTime(2026, 11, 15));
    final rows = await loadForExport(h.transactions, h.group, from, to);
    final csv = transactionsCsv(rows);
    expect(csv.startsWith('Date,Type,Category,Amount,Note,Added by\r\n2026-11-01,INCOME,'), isTrue);
    expect(csv, contains("'=SUM(A1)"));
    expect(csv, contains('"veg, fruit"'));
    expect(csv, isNot(contains('2026-10-09')));
    expect(csvField('say "hi"'), '"say ""hi"""');
  });

  test('ranges', () {
    final now = DateTime(2026, 1, 15);
    expect(exportRange(1, now), (DateTime(2025, 12), DateTime(2025, 12, 31)));
    expect(exportRange(2, now), (DateTime(2025, 11), DateTime(2026, 1, 31)));
    expect(exportRange(3, now), (DateTime(2026), DateTime(2026, 12, 31)));
  });

  testWidgets('Reports shows the month and Export hands over the file', (tester) async {
    tester.view.physicalSize = const Size(860, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = (await tester.runAsync(_seeded))!;
    addTearDown(h.close);
    String? sharedName;
    Widget app(Widget page) => ProviderScope(
          key: UniqueKey(),
          overrides: [
            dataSourceProvider.overrideWithValue(DataSource.local),
            clockProvider.overrideWithValue(fixedNow),
            activeLocalSessionProvider.overrideWith(() => _Session(h.session)),
            csvSharerProvider.overrideWithValue((name, bytes) async => sharedName = name),
          ],
          child: MaterialApp.router(
            theme: buildLightTheme(),
            routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (c, s) => page)]),
          ),
        );
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(app(const ReportsPage()));
    await settle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.textContaining('more than October'), findsOneWidget);
    expect(find.text('WHERE IT WENT IN NOVEMBER'), findsOneWidget);

    await tester.pumpWidget(app(const ExportPage()));
    await settle();
    await tester.tap(find.text('Export CSV'));
    await settle();
    expect(sharedName, 'spenticals-2026-11-to-2026-11.csv');
    expect(find.text('4 entries exported.'), findsOneWidget);
  });
}
