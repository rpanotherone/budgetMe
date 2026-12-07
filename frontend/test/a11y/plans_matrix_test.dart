import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/mock_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/page_harness.dart';
import '../support/plans_fakes.dart';

/// Every state of the Budget plan screen (modules 3-4) in the accessibility matrices: no overflow at 320x568 with
/// text scale 2.0 and at 360 wide in both themes, text contrast >= 4.5:1, tap targets >= 48 dp with labels.
class _State {
  const _State(this.name, this.repo, {this.group, this.go});

  final String name;
  final MockPlansRepository Function() repo;
  final String? group;
  final Future<void> Function(WidgetTester t)? go;
}

Future<void> _tap(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _toAllocate(WidgetTester t) async {
  await t.tap(find.byTooltip('Edit plan'));
  await t.pumpAndSettle();
  await _tap(t, 'Continue');
}

final List<_State> _states = <_State>[
  _State('plan with OK, NEARING and OVER rows', MockPlansRepository.new),
  _State('empty month', () => MockPlansRepository(seeded: false)),
  _State('empty month with a previous plan',
      () => MockPlansRepository(seedMonth: const PlanMonth(2026, 9))),
  _State(
      'error',
      () => MockPlansRepository.failing(
          const PlanUnavailableFailure('No connection. Check the network.'))),
  _State('viewer with a plan', () => MockPlansRepository(seedGroupId: 'g-flat'),
      group: 'g-flat'),
  _State('viewer, empty month', () => MockPlansRepository(seeded: false),
      group: 'g-flat'),
  _State('wizard: details', MockPlansRepository.new, go: (t) async {
    await t.tap(find.byTooltip('Edit plan'));
    await t.pumpAndSettle();
  }),
  _State('wizard: details with an error', MockPlansRepository.new,
      go: (t) async {
    await t.tap(find.byTooltip('Edit plan'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '0');
    await _tap(t, 'Continue');
  }),
  _State('wizard: allocate', MockPlansRepository.new, go: _toAllocate),
  _State('wizard: allocate over the total', MockPlansRepository.new,
      go: (t) async {
    await _toAllocate(t);
    final row = find.bySemanticsLabel(RegExp('^Edit Dining out allocation'));
    await t.ensureVisible(row);
    await t.tap(row);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '90000');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
  }),
  _State('wizard: allocation editor', MockPlansRepository.new, go: (t) async {
    await _toAllocate(t);
    final row = find.bySemanticsLabel(RegExp('^Edit Dining out allocation'));
    await t.ensureVisible(row);
    await t.tap(row);
    await t.pumpAndSettle();
  }),
  _State('wizard: category picker', MockPlansRepository.new, go: (t) async {
    await _toAllocate(t);
    final add = find.bySemanticsLabel('Add category').first;
    await t.ensureVisible(add);
    await t.tap(add);
    await t.pumpAndSettle();
  }),
  _State('wizard: review', MockPlansRepository.new, go: (t) async {
    await _toAllocate(t);
    await _tap(t, 'Continue to Review');
  }),
];

Future<void> _open(
  WidgetTester t,
  _State s, {
  required Size size,
  double scale = 1.0,
  bool light = false,
}) async {
  await pumpAppPage(
    t,
    '/budget-plan',
    const BudgetPlanPage(),
    size: size,
    textScale: scale,
    theme: light ? buildLightTheme() : buildDarkTheme(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 10, 13, 9)),
      ...plansOverrides(s.repo()),
      if (s.group != null)
        selectedGroupIdProvider.overrideWith(() => PickedGroup(s.group!)),
    ],
  );
  drainOverflow(t);
  if (s.go != null) await s.go!(t);
}

void main() {
  setUpAll(loadRoboto);

  for (final s in _states) {
    for (final light in <bool>[false, true]) {
      final theme = light ? 'light' : 'dark';
      testWidgets('Budget plan [${s.name}] 320x568 @2.0 $theme: no overflow',
          (t) async {
        await _open(t, s, size: const Size(320, 568), scale: 2.0, light: light);
        final e = t.takeException();
        expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
      });

      testWidgets('Budget plan [${s.name}] 360x740 $theme: no overflow',
          (t) async {
        await _open(t, s, size: const Size(360, 740), light: light);
        final e = t.takeException();
        expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
      });

      testWidgets('Budget plan [${s.name}] 360 $theme: text contrast >= 4.5:1',
          (t) async {
        final h = t.ensureSemantics();
        await _open(t, s, size: const Size(360, 2400), light: light);
        await expectLater(t, meetsGuideline(textContrastGuideline));
        h.dispose();
      });
    }

    testWidgets(
        'Budget plan [${s.name}] 360x740: tap targets >= 48 dp, labelled',
        (t) async {
      final h = t.ensureSemantics();
      await _open(t, s, size: const Size(360, 740));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();
    });
  }
}
