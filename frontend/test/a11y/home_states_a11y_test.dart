import 'dart:async';

import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_fakes.dart';
import '../support/page_harness.dart';
import '../support/plans_fakes.dart';

/// The Home STATES (not only the default one the page matrices pump): overflow at 320x568 with text scale 2.0 and at
/// 360 wide for 1.0 / 1.3 / 2.0, plus tap target size and labels (same guidelines as `a11y_baseline_test.dart`).
final _now = DateTime(2026, 3, 15, 9, 30);

typedef _Setup = Future<void> Function(WidgetTester tester);

class _Case {
  const _Case(this.data, {this.group, this.failure, this.after});

  final Dashboard? Function() data;
  final String? group;
  final DashboardFailure? failure;
  final _Setup? after;
}

const _over = DashboardBudget(
  planId: 'p1',
  planName: 'P',
  totalPaise: 6000000,
  spentPaise: 6680000,
  remainingPaise: -680000,
  percentUsed: 111.33,
  status: BudgetStatus.over,
);

const _nearing = DashboardBudget(
  planId: 'p1',
  planName: 'P',
  totalPaise: 1000000,
  spentPaise: 850000,
  remainingPaise: 150000,
  percentUsed: 85,
  status: BudgetStatus.nearing,
);

// Long names and large amounts on purpose: the narrowest layout must wrap or scale, not overflow.
const _crore = DashboardTotals(
    incomePaise: 999999999900, expensePaise: 888888888800, netPaise: 111111111100);

const _longAlerts = <DashboardCategory>[
  DashboardCategory(
    categoryId: 'a',
    categoryName: 'Entertainment, subscriptions and streaming services',
    spentPaise: 123456789,
    allocatedPaise: 100000000,
    percentUsed: 123.46,
    alertThresholdPct: 90,
    status: BudgetStatus.over,
  ),
  DashboardCategory(
    categoryId: 'b',
    categoryName: 'Groceries',
    spentPaise: 85000,
    allocatedPaise: 100000,
    percentUsed: 85,
    alertThresholdPct: 75,
    status: BudgetStatus.nearing,
  ),
];

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    expect(await loadRoboto(), isTrue,
        reason: 'Roboto not found under FLUTTER_ROOT; run via `flutter test`');
  });

  final cases = <String, _Case>{
    'home data': _Case(() => sampleDashboard()),
    'home nearing': _Case(() => sampleDashboard(budget: _nearing)),
    'home over budget': _Case(() => sampleDashboard(budget: _over)),
    'home no plan': _Case(
        () => sampleDashboard(budget: null, alerts: const <DashboardCategory>[])),
    'home empty': _Case(() => sampleDashboard(
          totals: DashboardTotals.zero,
          budget: null,
          top: const <DashboardCategory>[],
          alerts: const <DashboardCategory>[],
          recent: const [],
        )),
    'home long names and big amounts': _Case(() => sampleDashboard(
          totals: _crore,
          alerts: _longAlerts,
          recent: [
            dashTxn(
                description:
                    'A very long description of the thing I bought at the shop',
                amountPaise: 99999999900),
          ],
        )),
    'home error': _Case(() => null,
        failure: const DashboardUnavailableFailure(
            'Could not connect to the server.')),
    'home viewer': _Case(
        () => sampleDashboard(
            budget: null,
            alerts: const <DashboardCategory>[],
            recent: [dashTxn(canModify: false, groupId: 'g-flat')]),
        group: 'g-flat'),
    'home viewer empty': _Case(
        () => sampleDashboard(
            totals: DashboardTotals.zero,
            budget: null,
            top: const <DashboardCategory>[],
            alerts: const <DashboardCategory>[],
            recent: const []),
        group: 'g-flat'),
    'home editor': _Case(() => sampleDashboard(), group: 'g-business'),
    'home detail sheet': _Case(() => sampleDashboard(),
        after: (t) => _tap(t, find.text('Pizza Palace'))),
    'home detail sheet (viewer)': _Case(
        () => sampleDashboard(recent: [dashTxn(canModify: false)]),
        group: 'g-flat',
        after: (t) => _tap(t, find.text('Pizza Palace'))),
  };

  Future<void> pumpCase(
      WidgetTester tester, _Case c, Size size, double scale) async {
    final repo = StaticDashboardRepository(c.data(), failure: c.failure);
    await pumpAppPage(
      tester,
      '/home',
      const HomePage(),
      size: size,
      textScale: scale,
      overrides: <Override>[
        clockProvider.overrideWithValue(() => _now),
        ...plansOverrides(),
        ...homeOverrides(repo),
        if (c.group != null)
          selectedGroupIdProvider.overrideWith(() => PickedGroup(c.group!)),
      ],
    );
    if (c.after != null) await c.after!(tester);
  }

  for (final e in cases.entries) {
    for (final s in <(String, Size, double)>[
      ('320x568 @2.0', const Size(320, 568), 2.0),
      ('360x740 @1.0', const Size(360, 740), 1.0),
      ('360x740 @1.3', const Size(360, 740), 1.3),
      ('360x740 @2.0', const Size(360, 740), 2.0),
    ]) {
      testWidgets('${e.key} ${s.$1}: no overflow', (tester) async {
        await pumpCase(tester, e.value, s.$2, s.$3);
        final err = tester.takeException();
        expect(err, isNull,
            reason: err is FlutterError ? err.toStringDeep() : '$err');
      });
    }

    testWidgets('${e.key} @360px: tap targets >= 48dp and labelled',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCase(tester, e.value, const Size(360, 740), 1.0);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('home loading state: no overflow at 320x568 @2.0',
      (tester) async {
    final repo = StaticDashboardRepository(sampleDashboard())
      ..gate = Completer<void>();
    await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(320, 568),
        textScale: 2.0,
        settle: false,
        overrides: <Override>[
          clockProvider.overrideWithValue(() => _now),
          ...homeOverrides(repo),
        ]);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    repo.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('home loading state: no overflow at 360x740 @1.0',
      (tester) async {
    final repo = StaticDashboardRepository(sampleDashboard())
      ..gate = Completer<void>();
    await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(360, 740),
        settle: false,
        overrides: <Override>[
          clockProvider.overrideWithValue(() => _now),
          ...homeOverrides(repo),
        ]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    repo.gate!.complete();
    await tester.pumpAndSettle();
  });
}
