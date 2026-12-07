import 'dart:async';

import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/mock_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';
import '../../support/plans_fakes.dart';

const _oct = PlanMonth(2026, 10);
const _sep = PlanMonth(2026, 9);

class _Pick extends SelectedGroupId {
  _Pick(this.id);
  final String id;
  @override
  String? build() => id;
}

/// A mock whose bulk replace (and optionally create) fails with [replaceFailure] / [createFailure].
class _Flaky extends MockPlansRepository {
  _Flaky({this.replaceFailure, this.createFailure, super.seeded});

  PlanFailure? replaceFailure;
  PlanFailure? createFailure;

  @override
  Future<AllocationList> replaceAllocations(
      String groupId, String planId, List<AllocationDraft> allocations,
      {int? totalPaise}) {
    final f = replaceFailure;
    if (f != null) {
      calls.add('replace:$groupId:$planId');
      throw f;
    }
    return super.replaceAllocations(groupId, planId, allocations,
        totalPaise: totalPaise);
  }

  @override
  Future<Plan> create(String groupId,
      {required PlanMonth month,
      int? totalPaise,
      String? name,
      bool copyFromPrevious = false}) {
    final f = createFailure;
    if (f != null) throw f;
    return super.create(groupId,
        month: month,
        totalPaise: totalPaise,
        name: name,
        copyFromPrevious: copyFromPrevious);
  }
}

/// `current` waits for [gate] so the loading state can be seen.
class _Slow extends MockPlansRepository {
  final Completer<void> gate = Completer<void>();

  @override
  Future<PlanSummary> current(String groupId, {PlanMonth? month}) async {
    await gate.future;
    return super.current(groupId, month: month);
  }
}

Future<void> _open(
  WidgetTester tester, {
  MockPlansRepository? repo,
  String? group,
  Size size = const Size(430, 2200),
  double textScale = 1.0,
  bool settle = true,
  ThemeData? theme,
}) async {
  await pumpAppPage(
    tester,
    '/budget-plan',
    const BudgetPlanPage(),
    size: size,
    textScale: textScale,
    settle: settle,
    theme: theme,
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 10, 13, 9)),
      ...plansOverrides(repo ?? MockPlansRepository()),
      if (group != null)
        selectedGroupIdProvider.overrideWith(() => _Pick(group)),
    ],
  );
  drainOverflow(tester);
}

Finder _field(int i) => find.byType(TextField).at(i);

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

Future<void> _fillDetails(WidgetTester tester, String total,
    {String? name}) async {
  await tester.enterText(_field(0), total);
  if (name != null) await tester.enterText(_field(1), name);
  await tester.pump();
  await _tapText(tester, 'Continue');
}

/// Allocate step: add [category] with [amount] through the picker and the editor.
Future<void> _addAllocation(
    WidgetTester tester, String category, String amount) async {
  await tester.tap(find.bySemanticsLabel('Add category').first);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(
      of: find.byType(BottomSheet), matching: find.text(category)));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), amount);
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

BmEnvelopeState? _stateOf(WidgetTester tester, String name) => tester
    .widgetList<BmEnvelopeRow>(find.byType(BmEnvelopeRow))
    .firstWhere((r) => r.name == name)
    .state;

void main() {
  setUpAll(loadRoboto);

  test('thresholds are 75 / 80 / 90 with default 80', () {
    expect(budgetAlertThresholds, <int>[75, 80, 90]);
    expect(defaultAlertThreshold, 80);
  });

  group('data state (current plan from the API)', () {
    testWidgets('header card, unallocated, spent line and four envelope rows',
        (tester) async {
      await _open(tester);
      expect(find.text('October 2026 | Monthly Budget'), findsOneWidget);
      expect(find.text('64% allocated'), findsOneWidget); // 38,500 of 60,000
      expect(find.text('Total envelope: ₹60,000'), findsOneWidget);
      expect(find.text('Unallocated'), findsOneWidget);
      expect(find.text('₹21,500'), findsOneWidget);
      expect(find.text('Spent ₹28,600 (48% of the total)'), findsOneWidget);
      expect(find.byType(BmEnvelopeRow), findsNWidgets(4));
      expect(find.text('₹9,200 / ₹10,000'), findsOneWidget); // Dining
      expect(find.text('Dining out'), findsOneWidget);
    });

    testWidgets('OK, NEARING and OVER rows are coloured and worded',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(_stateOf(tester, 'Dining out'), BmEnvelopeState.nearing); // 92%
      expect(_stateOf(tester, 'Groceries'), BmEnvelopeState.ok); // 65%
      expect(_stateOf(tester, 'Transport'), BmEnvelopeState.over);
      expect(_stateOf(tester, 'Housing & rent'), BmEnvelopeState.ok);
      expect(find.text('Nearing the limit | alert at 80%'), findsOneWidget);
      expect(find.text('Over by ₹400 | alert at 75%'), findsOneWidget);
      expect(find.text('Alert at 80%'), findsOneWidget); // Groceries
      expect(find.text('Alert at 90%'), findsOneWidget); // Housing
      expect(
          find.bySemanticsLabel(RegExp(r'Transport, .*105 percent, over budget')),
          findsOneWidget);
      expect(
          find.bySemanticsLabel(
              RegExp(r'Dining out, .*92 percent, nearing the limit')),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('spent outside allocations is shown when there is some',
        (tester) async {
      final repo = MockPlansRepository(spentPaise: <String, int>{
        'sys-dining': 100000,
        'unbudgeted': 25050,
      });
      await _open(tester, repo: repo);
      expect(find.text('Spent outside these categories'), findsOneWidget);
      expect(find.text('₹250.50'), findsOneWidget);
    });

    testWidgets('a plan without allocations says so', (tester) async {
      final repo = MockPlansRepository(seeded: false);
      await repo.create('g-personal', month: _oct, totalPaise: 5000000);
      await _open(tester, repo: repo);
      expect(find.text('0% allocated'), findsOneWidget);
      expect(find.text('No categories yet'), findsOneWidget);
      expect(find.text('Edit plan'), findsWidgets);
    });

    testWidgets('amounts with paise are exact', (tester) async {
      final repo = MockPlansRepository(seeded: false);
      final p = await repo.create('g-personal',
          month: _oct, totalPaise: 1000033, name: 'Odd paise');
      await repo.replaceAllocations('g-personal', p.id, const <AllocationDraft>[
        AllocationDraft(categoryId: 'sys-dining', amountPaise: 333333),
        AllocationDraft(categoryId: 'sys-groceries', amountPaise: 333333),
        AllocationDraft(categoryId: 'sys-transport', amountPaise: 333367),
      ]);
      await _open(tester, repo: repo);
      expect(find.text('Total envelope: ₹10,000.33'), findsOneWidget);
      expect(find.text('100% allocated'), findsOneWidget);
      expect(find.text('Everything is allocated'), findsOneWidget);
      expect(find.text('Odd paise'), findsOneWidget); // not the default name
    });
  });

  group('loading, empty and error states', () {
    testWidgets('loading shows the skeleton, then the plan', (tester) async {
      final repo = _Slow();
      await _open(tester, repo: repo, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(BmLoading), findsWidgets);
      expect(find.text('64% allocated'), findsNothing);
      repo.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('64% allocated'), findsOneWidget);
    });

    testWidgets('empty: No plan for this month with Create plan (ADMIN)',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      expect(find.text('No plan for this month'), findsOneWidget);
      expect(find.text('Create plan'), findsOneWidget);
      expect(find.text('Copy from last month'), findsNothing);
      expect(find.byType(BmEnvelopeRow), findsNothing);
      expect(find.byType(BmBottomNav), findsOneWidget);
    });

    testWidgets('empty with a previous plan also offers Copy from last month',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seedMonth: _sep));
      expect(find.text('No plan for this month'), findsOneWidget);
      expect(find.text('Create plan'), findsOneWidget);
      expect(find.text('Copy from last month'), findsOneWidget);
    });

    testWidgets('network error: message and Retry reloads', (tester) async {
      final repo = MockPlansRepository.failing(
          const PlanUnavailableFailure('No connection. Check the network.'));
      await _open(tester, repo: repo);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('No connection. Check the network.'), findsOneWidget);
      final before = repo.calls.where((c) => c.startsWith('current:')).length;
      repo.failure = null;
      await _tapText(tester, 'Retry');
      expect(repo.calls.where((c) => c.startsWith('current:')).length,
          greaterThan(before));
      expect(find.text('Something went wrong'), findsNothing);
    });

    testWidgets('404 Group not found: the group is gone', (tester) async {
      final repo = MockPlansRepository.failing(
          const PlanNotFoundFailure('Group not found'));
      await _open(tester, repo: repo);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });
  });

  group('roles', () {
    testWidgets('VIEWER reads the plan and has no actions', (tester) async {
      await _open(tester,
          group: 'g-flat', repo: MockPlansRepository(seedGroupId: 'g-flat'));
      expect(find.text('64% allocated'), findsOneWidget);
      expect(find.text('Edit plan'), findsNothing);
      expect(find.byTooltip('Edit plan'), findsNothing);
      expect(find.byTooltip('Plan actions'), findsNothing);
      expect(
          find.text('You can view this plan. Admins and editors can change it.'),
          findsOneWidget);
    });

    testWidgets('VIEWER with no plan sees no Create plan', (tester) async {
      await _open(tester,
          group: 'g-flat', repo: MockPlansRepository(seeded: false));
      expect(find.text('No plan for this month'), findsOneWidget);
      expect(find.text('Ask an admin or editor of this group to create one.'),
          findsOneWidget);
      expect(find.text('Create plan'), findsNothing);
      expect(find.text('Copy from last month'), findsNothing);
    });

    for (final g in <String>['g-business', 'g-personal']) {
      testWidgets('$g (${g == 'g-business' ? 'EDITOR' : 'ADMIN'}) sees Edit plan and the actions menu',
          (tester) async {
        await _open(tester,
            group: g, repo: MockPlansRepository(seedGroupId: g));
        expect(find.text('Edit plan'), findsOneWidget);
        expect(find.byTooltip('Plan actions'), findsOneWidget);
        expect(find.byTooltip('Edit plan'), findsOneWidget);
      });
    }
  });

  group('month switcher', () {
    testWidgets('previous and next month load that month', (tester) async {
      final repo = MockPlansRepository();
      await _open(tester, repo: repo);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('No plan for this month'), findsOneWidget);
      expect(repo.calls, contains('current:g-personal:2026-09'));
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('64% allocated'), findsOneWidget);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('No plan for this month'), findsOneWidget);
    });

    testWidgets('December to January crosses the year both ways',
        (tester) async {
      final repo = MockPlansRepository(seedMonth: const PlanMonth(2027, 1));
      await _open(tester, repo: repo);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      expect(find.text('January 2027'), findsOneWidget);
      expect(find.text('64% allocated'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
    });

    testWidgets('the switcher stops at the API range (2020-01)',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      final container = ProviderScope.containerOf(
          tester.element(find.byType(BudgetPlanPage)));
      container
          .read(selectedPlanMonthProvider.notifier)
          .select(const PlanMonth(2020, 1));
      await tester.pumpAndSettle();
      expect(find.text('January 2020'), findsOneWidget);
      final prev = tester.widget<IconButton>(find.ancestor(
          of: find.byTooltip('Previous month'),
          matching: find.byType(IconButton)));
      expect(prev.onPressed, isNull);
    });
  });

  group('create flow (Details -> Allocate -> Review, one atomic bulk save)',
      () {
    testWidgets('empty month: create a plan end to end', (tester) async {
      final repo = MockPlansRepository(seeded: false);
      await _open(tester, repo: repo);
      await _tapText(tester, 'Create plan');
      expect(find.text('Plan details'), findsOneWidget);
      expect(find.text('October 2026'), findsWidgets);
      await _fillDetails(tester, '50000', name: 'Diwali month');
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.text('No categories yet'), findsOneWidget);
      await _addAllocation(tester, 'Groceries', '12000');
      await _addAllocation(tester, 'Transport', '8000.50');
      expect(find.text('40% allocated'), findsOneWidget); // 20,000.50 / 50,000
      expect(find.text('₹29,999.50'), findsOneWidget);
      await _tapText(tester, 'Continue to Review');
      expect(find.text('Review'), findsWidgets);
      expect(find.text('Diwali month'), findsOneWidget);
      await _tapText(tester, 'Save plan');
      expect(find.text('Plan saved.'), findsOneWidget);
      // exactly one create and ONE bulk replace, no per-row calls
      expect(repo.calls.where((c) => c.startsWith('create:')).length, 1);
      expect(repo.calls.where((c) => c.startsWith('replace:')).length, 1);
      expect(repo.calls.any((c) => c.startsWith('upsert:')), isFalse);
      expect(repo.lastReplaceTotalPaise, 5000000);
      expect(repo.lastReplace.map((a) => a.categoryId),
          <String>['sys-groceries', 'sys-transport']);
      expect(repo.lastReplace.map((a) => a.amountPaise),
          <int>[1200000, 800050]);
      expect(repo.lastReplace.every((a) => a.alertThresholdPct == null),
          isTrue); // default 80 is not sent
      expect(find.text('Diwali month'), findsOneWidget);
      expect(find.text('Total envelope: ₹50,000'), findsOneWidget);
      expect(find.byType(BmEnvelopeRow), findsNWidgets(2));
    });

    testWidgets('Details validates the total before going on', (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _tapText(tester, 'Continue');
      expect(find.text('Enter the total budget for the month'),
          findsOneWidget);
      await tester.enterText(_field(0), '0');
      await _tapText(tester, 'Continue');
      expect(find.text('The total must be greater than 0'), findsOneWidget);
      await tester.enterText(_field(0), '100000001');
      await _tapText(tester, 'Continue');
      expect(find.textContaining('The total can be at most'), findsOneWidget);
      await tester.enterText(_field(0), '10.505');
      await _tapText(tester, 'Continue');
      expect(find.text('Use at most 2 decimal places'), findsOneWidget);
      expect(find.text('Plan details'), findsOneWidget); // still Details
    });

    testWidgets('a month that already has a plan is caught before the save',
        (tester) async {
      final repo = MockPlansRepository(seedMonth: _oct);
      await _open(tester, repo: repo);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Create plan'); // September
      expect(find.text('September 2026'), findsWidgets);
      await tester.tap(find.byTooltip('Next month')); // October has a plan
      await tester.pumpAndSettle();
      await _fillDetails(tester, '1000');
      expect(
          find.text(
              'This group already has a plan for this month. Archive it first'),
          findsOneWidget);
      expect(find.text('Plan details'), findsOneWidget);
      expect(repo.calls.any((c) => c.startsWith('create:')), isFalse);
    });

    testWidgets('allocation editor rejects 0 and over 1 crore inline',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await tester.tap(find.bySemanticsLabel('Add category').first);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text('Groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Amount must be greater than 0'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '10000001');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('An allocation can be at most'),
          findsOneWidget);
      expect(find.text('Groceries allocation'), findsOneWidget); // still open
    });

    testWidgets('threshold choice 75 / 80 / 90 is saved and sent',
        (tester) async {
      final repo = MockPlansRepository(seeded: false);
      await _open(tester, repo: repo);
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await tester.tap(find.bySemanticsLabel('Add category').first);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text('Dining out')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '5000');
      await tester.tap(find.bySemanticsLabel('90%'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Alert at 90%'), findsOneWidget);
      await _tapText(tester, 'Continue to Review');
      await _tapText(tester, 'Save plan');
      expect(repo.lastReplace.single.alertThresholdPct, 90);
    });

    testWidgets('over-allocated: red label, banner and Continue locked',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '10000');
      await _addAllocation(tester, 'Groceries', '6000');
      await _addAllocation(tester, 'Transport', '5000.50');
      expect(find.text('Over-allocated by ₹1,000.50'), findsOneWidget);
      expect(find.text('−₹1,000.50'), findsOneWidget);
      expect(
          find.text(
              'Allocations exceed the total envelope by ₹1,000.50. Reduce a category to continue.'),
          findsOneWidget);
      TextButton cont() => tester.widget<TextButton>(find
          .ancestor(
              of: find.text('Continue to Review'),
              matching: find.byType(TextButton))
          .first);
      expect(cont().onPressed, isNull);
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Transport allocation')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '4000');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Over-allocated by ₹1,000.50'), findsNothing);
      expect(find.text('Everything is allocated'), findsOneWidget);
      expect(cont().onPressed, isNotNull);
    });

    testWidgets('fully allocated: success label and ₹0', (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '10000');
      await _addAllocation(tester, 'Groceries', '10000');
      expect(find.text('Everything is allocated'), findsOneWidget);
      expect(find.text('₹0'), findsOneWidget);
      final cont = tester.widget<TextButton>(find
          .ancestor(
              of: find.text('Continue to Review'),
              matching: find.byType(TextButton))
          .first);
      expect(cont.onPressed, isNotNull);
    });

    testWidgets('parent and child overlap is explained, not offered silently',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await _addAllocation(tester, 'Groceries', '5000');
      await tester.tap(find.bySemanticsLabel('Add category').first);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Groceries')),
          findsNothing); // already in the plan
      expect(
          find.descendant(
              of: sheet,
              matching: find.text('Already covered by its category in the plan')),
          findsNWidgets(2)); // both sub-categories of Groceries
      expect(find.descendant(of: sheet, matching: find.text('Restaurants')),
          findsOneWidget); // a child of another parent is fine
      await tester
          .tap(find.descendant(of: sheet, matching: find.text('Milk & dairy')));
      await tester.pumpAndSettle();
      expect(find.text('Cannot add this category'), findsOneWidget);
      expect(
          find.text(
              "'Groceries' and its sub-category 'Milk & dairy' cannot both have an allocation in the same plan. Keep only one of them"),
          findsOneWidget);
    });

    testWidgets('a parent is blocked when one of its children is in the plan',
        (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await _addAllocation(tester, 'Restaurants', '3000');
      await tester.tap(find.bySemanticsLabel('Add category').first);
      await tester.pumpAndSettle();
      expect(find.text('Overlaps with a sub-category already in the plan'),
          findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text('Dining out')));
      await tester.pumpAndSettle();
      expect(
          find.text(
              "'Dining out' and its sub-category 'Restaurants' cannot both have an allocation in the same plan. Keep only one of them"),
          findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // two different children of one parent are allowed
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text('Cafes & chai')));
      await tester.pumpAndSettle();
      expect(find.text('Cafes & chai allocation'), findsOneWidget);
    });

    testWidgets('Remove from plan drops a line', (tester) async {
      await _open(tester, repo: MockPlansRepository(seeded: false));
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await _addAllocation(tester, 'Groceries', '5000');
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Groceries allocation')));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Remove from plan');
      expect(find.text('No categories yet'), findsOneWidget);
    });
  });

  group('edit flow (same wizard, prefilled)', () {
    testWidgets('Edit plan prefills, saves with one bulk call and a rename',
        (tester) async {
      final repo = MockPlansRepository();
      await _open(tester, repo: repo);
      await _tapText(tester, 'Edit plan');
      expect(find.text('Plan details'), findsOneWidget);
      expect(find.text('The month of an existing plan cannot be changed.'),
          findsOneWidget);
      expect(tester.widget<TextField>(_field(0)).controller!.text, '60000');
      expect(tester.widget<TextField>(_field(1)).controller!.text,
          'October 2026 budget');
      await tester.enterText(_field(0), '70000');
      await tester.enterText(_field(1), 'Festival plan');
      await _tapText(tester, 'Continue');
      expect(find.byType(BmEnvelopeRow), findsNWidgets(4));
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Dining out allocation')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12000');
      await tester.tap(find.bySemanticsLabel('90%'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Continue to Review');
      await _tapText(tester, 'Save plan');
      expect(find.text('Plan saved.'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('create:')), isEmpty);
      expect(repo.calls.where((c) => c.startsWith('replace:')).length, 1);
      expect(repo.calls.where((c) => c.startsWith('update:')).length, 1);
      expect(repo.lastReplaceTotalPaise, 7000000);
      final dining =
          repo.lastReplace.firstWhere((a) => a.categoryId == 'sys-dining');
      expect(dining.amountPaise, 1200000);
      expect(dining.alertThresholdPct, 90);
      expect(find.text('Total envelope: ₹70,000'), findsOneWidget);
      expect(find.text('Festival plan'), findsOneWidget);
    });

    testWidgets('the overflow menu Edit plan opens the same wizard',
        (tester) async {
      await _open(tester);
      await tester.tap(find.byTooltip('Plan actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit plan').last);
      await tester.pumpAndSettle();
      expect(find.text('Plan details'), findsOneWidget);
    });
  });

  group('copy from last month', () {
    testWidgets('copies the previous plan and says how many allocations',
        (tester) async {
      final repo = MockPlansRepository(seedMonth: _sep);
      await _open(tester, repo: repo);
      await _tapText(tester, 'Copy from last month');
      expect(find.text('Copied 4 allocations from last month.'),
          findsOneWidget);
      expect(repo.calls, contains('create:g-personal:2026-10:copy'));
      expect(find.text('64% allocated'), findsOneWidget);
      expect(find.byType(BmEnvelopeRow), findsNWidgets(4));
    });

    testWidgets('a vanished previous plan shows the server message',
        (tester) async {
      final repo = MockPlansRepository(seedMonth: _sep);
      await _open(tester, repo: repo);
      final p = (await repo.list('g-personal')).single;
      await repo.archive('g-personal', p.id); // archived behind the user's back
      await _tapText(tester, 'Copy from last month');
      expect(find.text('There is no plan for the previous month to copy from'),
          findsOneWidget);
    });
  });

  group('archive and delete (overflow menu)', () {
    testWidgets('archive asks first, then the month is empty again',
        (tester) async {
      final repo = MockPlansRepository();
      await _open(tester, repo: repo);
      await tester.tap(find.byTooltip('Plan actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive plan'));
      await tester.pumpAndSettle();
      expect(find.text('Archive this plan?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.calls.any((c) => c.startsWith('archive:')), isFalse);
      await tester.tap(find.byTooltip('Plan actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive').last);
      await tester.pumpAndSettle();
      expect(find.text('Plan archived.'), findsOneWidget);
      expect(find.text('No plan for this month'), findsOneWidget);
    });

    testWidgets('delete asks first and removes the plan', (tester) async {
      final repo = MockPlansRepository();
      await _open(tester, repo: repo);
      await tester.tap(find.byTooltip('Plan actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete plan'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this plan?'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Plan deleted.'), findsOneWidget);
      expect(find.text('No plan for this month'), findsOneWidget);
    });

    testWidgets('delete with transactions shows the 409 message verbatim',
        (tester) async {
      final repo = MockPlansRepository(monthsWithTransactions: {_oct});
      await _open(tester, repo: repo);
      await tester.tap(find.byTooltip('Plan actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(
          find.text(
              'This plan has transactions and cannot be deleted. Archive it instead'),
          findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('64% allocated'), findsOneWidget); // still there
    });
  });

  group('server errors while saving keep the wizard usable', () {
    Future<void> toReview(WidgetTester tester, MockPlansRepository repo) async {
      await _open(tester, repo: repo);
      await _tapText(tester, 'Create plan');
      await _fillDetails(tester, '50000');
      await _addAllocation(tester, 'Groceries', '5000');
      await _tapText(tester, 'Continue to Review');
    }

    testWidgets('409 on the bulk save: message in a dialog, still on Review',
        (tester) async {
      const msg =
          'The allocations (INR 60000.00) would be more than the plan total (INR 50000.00). Raise the total or lower an allocation';
      final repo = _Flaky(
          seeded: false, replaceFailure: const PlanConflictFailure(msg));
      await toReview(tester, repo);
      await _tapText(tester, 'Save plan');
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(find.text(msg), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Save plan'), findsOneWidget); // wizard kept
      repo.replaceFailure = null;
      await _tapText(tester, 'Save plan');
      expect(find.text('Plan saved.'), findsOneWidget);
      // the plan exists after the first attempt: only the bulk call repeats
      expect(repo.calls.where((c) => c.startsWith('create:')).length, 1);
      expect(repo.calls.where((c) => c.startsWith('replace:')).length, 2);
    });

    testWidgets('409 month already has a plan on create', (tester) async {
      final repo = _Flaky(
          seeded: false,
          createFailure: const PlanConflictFailure(
              'This group already has a plan for this month. Archive it first'));
      await toReview(tester, repo);
      await _tapText(tester, 'Save plan');
      expect(
          find.text(
              'This group already has a plan for this month. Archive it first'),
          findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Save plan'), findsOneWidget);
    });

    testWidgets('403 (role changed): dialog, then back to the plan',
        (tester) async {
      final repo = _Flaky(
          seeded: false,
          replaceFailure: const PlanForbiddenFailure(
              'You do not have permission to do this in this group'));
      await toReview(tester, repo);
      await _tapText(tester, 'Save plan');
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.textContaining('Your role may have changed.'),
          findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Save plan'), findsNothing);
      expect(find.text('Plan details'), findsNothing);
    });

    testWidgets('404 Group not found: snack and back to the plan view',
        (tester) async {
      final repo = _Flaky(
          seeded: false,
          replaceFailure: const PlanNotFoundFailure('Group not found'));
      await toReview(tester, repo);
      await _tapText(tester, 'Save plan');
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
      expect(find.text('Save plan'), findsNothing);
    });

    testWidgets('404 Plan not found while editing: refreshed', (tester) async {
      final repo =
          _Flaky(replaceFailure: const PlanNotFoundFailure('Plan not found'));
      await _open(tester, repo: repo);
      await _tapText(tester, 'Edit plan');
      await _tapText(tester, 'Continue');
      await _tapText(tester, 'Continue to Review');
      await _tapText(tester, 'Save plan');
      expect(find.text('That plan no longer exists. The page was refreshed.'),
          findsOneWidget);
      expect(find.text('Save plan'), findsNothing);
    });

    testWidgets('network error: snack, wizard kept for a retry',
        (tester) async {
      final repo = _Flaky(
          seeded: false,
          replaceFailure:
              const PlanUnavailableFailure('No connection. Check the network.'));
      await toReview(tester, repo);
      await _tapText(tester, 'Save plan');
      expect(find.text('No connection. Check the network.'), findsOneWidget);
      expect(find.text('Save plan'), findsOneWidget);
    });
  });

  group('Plans tab navigation (CTO decision A)', () {
    Future<void> toAllocate(WidgetTester tester) async {
      await _open(tester);
      await _tapText(tester, 'Edit plan');
      await _tapText(tester, 'Continue');
    }

    testWidgets('bottom nav on Details, Allocate and Review; no top-row Back',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(find.byType(BmBottomNav), findsOneWidget);
      await _tapText(tester, 'Edit plan');
      expect(find.text('Plan details'), findsOneWidget);
      expect(find.byType(BmBottomNav), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.text('Back'), findsNothing); // hidden on step 1
      await _tapText(tester, 'Continue');
      expect(find.byType(BmBottomNav), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('Back'), findsOneWidget);
      await _tapText(tester, 'Continue to Review');
      expect(find.byType(BmBottomNav), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Save plan'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('footer Back and the step indicator keep the allocations',
        (tester) async {
      await toAllocate(tester);
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Dining out allocation')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12345');
      await tester.tap(find.bySemanticsLabel('90%'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Continue to Review');
      expect(find.textContaining('₹12,345'), findsWidgets);
      await _tapText(tester, 'Back'); // Review -> Allocate
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.textContaining('/ ₹12,345'), findsOneWidget);
      expect(find.text('Alert at 90%'), findsNWidgets(2)); // Dining + Housing
      await _tapText(tester, 'Back'); // Allocate -> Details
      expect(find.text('Plan details'), findsOneWidget);
      expect(tester.widget<TextField>(_field(0)).controller!.text, '60000');
      await _tapText(tester, 'Continue');
      await _tapText(tester, 'Continue to Review');
      await tester.tap(find.bySemanticsLabel('Step 2, Allocate'));
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.textContaining('/ ₹12,345'), findsOneWidget);
    });

    testWidgets('system back on Allocate returns to Details, not out',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      await _tapText(tester, 'Edit plan');
      await tester.enterText(_field(0), '65000');
      await _tapText(tester, 'Continue');
      expect(find.text('Category allocations'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Plan details'), findsOneWidget);
      expect(tester.widget<TextField>(_field(0)).controller!.text, '65000');
      handle.dispose();
    });

    testWidgets('system back on Review returns to Allocate', (tester) async {
      await toAllocate(tester);
      await _tapText(tester, 'Continue to Review');
      expect(find.text('Save plan'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.text('Save plan'), findsNothing);
    });

    testWidgets('Cancel on Details returns to the plan', (tester) async {
      await _open(tester);
      await _tapText(tester, 'Edit plan');
      await _tapText(tester, 'Cancel');
      expect(find.text('64% allocated'), findsOneWidget);
    });

    for (final scale in <double>[1.3, 1.5]) {
      testWidgets('${scale}x text: Continue stays above the nav', (tester) async {
        await _open(tester, textScale: scale, size: const Size(390, 700));
        await tester.tap(find.byTooltip('Edit plan'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Continue'));
        await _tapText(tester, 'Continue');
        await tester.ensureVisible(find.text('Continue to Review'));
        await tester.pump();
        final cont = tester.getRect(find.text('Continue to Review'));
        final nav = tester.getRect(find.byType(BmBottomNav));
        expect(cont.bottom, lessThanOrEqualTo(nav.top));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('layout: no overflow in either theme', () {
    for (final (size, scale) in <(Size, double)>[
      (const Size(320, 568), 2.0),
      (const Size(360, 740), 1.5),
      (const Size(360, 740), 1.0),
    ]) {
      for (final dark in <bool>[true, false]) {
        final label =
            '${size.width.toInt()}x${size.height.toInt()} text $scale ${dark ? 'dark' : 'light'}';
        ThemeData theme() => dark ? buildDarkTheme() : buildLightTheme();

        testWidgets('plan and every wizard step at $label', (tester) async {
          await _open(tester, size: size, textScale: scale, theme: theme());
          expect(tester.takeException(), isNull, reason: 'plan');
          await tester.tap(find.byTooltip('Edit plan'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'details');
          await tester.ensureVisible(find.text('Continue'));
          await _tapText(tester, 'Continue');
          expect(tester.takeException(), isNull, reason: 'allocate');
          final dining = find.bySemanticsLabel(RegExp('^Edit Dining out allocation'));
          await tester.ensureVisible(dining);
          await tester.tap(dining);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'editor');
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Continue to Review'));
          await _tapText(tester, 'Continue to Review');
          expect(tester.takeException(), isNull, reason: 'review');
          expect(find.byType(BmBottomNav), findsOneWidget);
        });

        testWidgets('empty month and category picker at $label', (tester) async {
          await _open(tester,
              repo: MockPlansRepository(seedMonth: _sep),
              size: size,
              textScale: scale,
              theme: theme());
          expect(tester.takeException(), isNull, reason: 'empty');
          expect(find.byType(BmBottomNav), findsOneWidget);
          await tester.scrollUntilVisible(find.text('Create plan'), 300,
              scrollable: find.byType(Scrollable).first);
          await _tapText(tester, 'Create plan');
          await tester.enterText(find.byType(TextField).at(0), '50000');
          await tester.ensureVisible(find.text('Continue'));
          await _tapText(tester, 'Continue');
          await tester.ensureVisible(find.bySemanticsLabel('Add category').first);
          await tester.tap(find.bySemanticsLabel('Add category').first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'picker');
        });
      }
    }
  });
}
