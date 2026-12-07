import 'dart:async';

import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/page_harness.dart';

const _p = 'g-personal';

/// Reads wait for [gate] (loading state).
class _Gated extends MockCategoriesRepository {
  final Completer<void> gate = Completer<void>();

  @override
  Future<CategoryList> list(String groupId,
      {CategoryType? type,
      bool includeHidden = false,
      bool includeArchived = false}) async {
    await gate.future;
    return super.list(groupId,
        type: type,
        includeHidden: includeHidden,
        includeArchived: includeArchived);
  }
}

/// A server that sends an icon key and a colour this app does not know.
class _Weird extends MockCategoriesRepository {
  @override
  Future<CategoryList> list(String groupId,
      {CategoryType? type,
      bool includeHidden = false,
      bool includeArchived = false}) async {
    return const CategoryList(
      categories: <Category>[
        Category(
            id: 'w',
            type: CategoryType.expense,
            name: 'Mystery',
            icon: 'warp_drive',
            color: 'not-a-colour',
            isSystem: true),
        Category(
            id: 'n',
            type: CategoryType.expense,
            name: 'Plain',
            isSystem: false),
      ],
      counts: <CategoryType, int>{CategoryType.expense: 2},
    );
  }
}

/// One top-level category without children.
class _Single extends MockCategoriesRepository {
  @override
  Future<CategoryList> list(String groupId,
      {CategoryType? type,
      bool includeHidden = false,
      bool includeArchived = false}) async {
    return const CategoryList(
      categories: <Category>[
        Category(id: 'n', type: CategoryType.expense, name: 'Plain', isSystem: false),
      ],
      counts: <CategoryType, int>{CategoryType.expense: 1},
    );
  }
}

class _Pick extends SelectedGroupId {
  _Pick(this.id);
  final String? id;

  @override
  String? build() => id;
}

const _big = Size(430, 2400);

Future<GoRouter> _pump(
  WidgetTester tester,
  String path,
  Widget page, {
  MockCategoriesRepository? repo,
  MockGroupsRepository? groups,
  String? group,
  Size size = _big,
  bool light = false,
  double textScale = 1.0,
  bool settle = true,
}) {
  return pumpAppPage(tester, path, page,
      size: size,
      textScale: textScale,
      settle: settle,
      theme: light ? buildLightTheme() : buildDarkTheme(),
      overrides: <Override>[
        ...groupsOverrides(groups),
        ...categoriesOverrides(repo),
        if (group != null)
          selectedGroupIdProvider.overrideWith(() => _Pick(group)),
      ]);
}

Future<GoRouter> _pumpList(
  WidgetTester tester, {
  MockCategoriesRepository? repo,
  String? group,
  Size size = _big,
  bool light = false,
  double textScale = 1.0,
}) =>
    _pump(tester, '/categories', const CategoriesPage(),
        repo: repo,
        group: group,
        size: size,
        light: light,
        textScale: textScale);

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

/// Unfolds every parent that has sub-categories (they start folded).
Future<void> _expandAll(WidgetTester tester) async {
  final chevrons = find.byWidgetPredicate(
      (w) => w is IconButton && (w.tooltip?.startsWith('Expand ') ?? false));
  while (chevrons.evaluate().isNotEmpty) {
    await tester.ensureVisible(chevrons.first);
    await tester.tap(chevrons.first);
    await tester.pumpAndSettle();
  }
}

Future<void> _menu(WidgetTester tester, String name, String item) async {
  final f = find.byTooltip('Actions for $name');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

/// A Text widget with exactly [data] (find.text also matches the value of a text field).
Finder _label(String data) =>
    find.byWidgetPredicate((w) => w is Text && w.data == data);

void main() {
  setUpAll(loadRoboto);

  group('Categories: states', () {
    testWidgets('loading shows the skeleton, then the data', (tester) async {
      final repo = _Gated();
      await _pump(tester, '/categories', const CategoriesPage(),
          repo: repo, settle: false);
      await tester.pump();
      expect(find.byType(BmLoading), findsOneWidget);
      repo.gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(BmLoading), findsNothing);
      expect(find.text('Groceries'), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets('data: tabs with API counts, tags, sub-categories'
          ' (${light ? 'light' : 'dark'})', (tester) async {
        await _pumpList(tester, light: light);
        expect(drainOverflow(tester), 0);
        expect(find.text('Expense · 4'), findsOneWidget);
        expect(find.text('Income · 2'), findsOneWidget);
        expect(find.text('Housing & rent'), findsOneWidget);
        expect(find.text('Rent'), findsNothing, reason: 'sub-categories start folded');
        await _expandAll(tester);
        expect(find.text('Rent'), findsOneWidget);
        expect(find.text('Cafes & chai'), findsOneWidget);
        // every system row carries the Default tag: 4 parents + 7 children
        expect(find.text('Default'), findsNWidgets(11));
        expect(find.text('2 sub-categories'), findsNWidgets(3));
        expect(find.text('Salary'), findsNothing, reason: 'income tab');
        // no invented amounts
        expect(find.textContaining('₹'), findsNothing);
        expect(find.textContaining('Spent'), findsNothing);
        expect(find.textContaining('can be renamed or hidden, not deleted'),
            findsOneWidget);
        // admin of the personal group
        expect(find.text('Admin'), findsOneWidget);
        expect(find.byTooltip('Add category'), findsOneWidget);
        expect(find.byTooltip('Actions for Groceries'), findsOneWidget);
      });
    }

    testWidgets('Income tab', (tester) async {
      await _pumpList(tester);
      await _tapText(tester, 'Income · 2');
      expect(find.text('Salary'), findsOneWidget);
      await _expandAll(tester);
      expect(find.text('Monthly salary'), findsOneWidget);
      expect(find.text('Groceries'), findsNothing);
    });

    testWidgets('sub-categories fold: the chevron opens and closes them, state has a clear label',
        (tester) async {
      await _pumpList(tester);
      expect(find.text('Rent'), findsNothing);
      final open = find.byTooltip('Expand Housing & rent sub-categories');
      expect(open, findsOneWidget);
      expect(tester.getSize(open).height, greaterThanOrEqualTo(48));
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Rent'), findsOneWidget);
      expect(find.text('Cafes & chai'), findsNothing, reason: 'only the opened parent');
      final close = find.byTooltip('Collapse Housing & rent sub-categories');
      expect(close, findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.text('Rent'), findsNothing);
    });

    testWidgets('a category without sub-categories has no chevron', (tester) async {
      await _pumpList(tester, repo: _Single());
      expect(find.text('Plain'), findsOneWidget);
      expect(find.byTooltip('Expand Plain sub-categories'), findsNothing);
    });

    testWidgets('empty tab', (tester) async {
      await _pumpList(tester, repo: MockCategoriesRepository(seeded: false));
      expect(find.text('Expense · 0'), findsOneWidget);
      expect(find.text('No expense categories'), findsOneWidget);
      expect(find.text('Add category'), findsOneWidget);
      await _tapText(tester, 'Add category');
      expect(find.text('Save Category'), findsOneWidget);
    });

    testWidgets('empty tab for a viewer has no add button', (tester) async {
      await _pumpList(tester,
          repo: MockCategoriesRepository(seeded: false), group: 'g-flat');
      expect(find.text('No expense categories'), findsOneWidget);
      expect(find.text('Add category'), findsNothing);
      expect(find.byTooltip('Add category'), findsNothing);
    });

    testWidgets('error with Retry', (tester) async {
      final repo = MockCategoriesRepository.failing(
          const CategoryUnavailableFailure(
              'Could not connect to the server. Check your internet connection.'));
      await _pumpList(tester, repo: repo);
      expect(find.text('Could not connect to the server. Check your internet connection.'),
          findsOneWidget);
      repo.failure = null;
      await _tapText(tester, 'Retry');
      expect(find.text('Groceries'), findsOneWidget);
    });

    testWidgets('404 Group not found: explained, Retry goes to personal group',
        (tester) async {
      final repo = MockCategoriesRepository.failing(
          const CategoryNotFoundFailure('Group not found'));
      await _pumpList(tester, repo: repo, group: 'g-family');
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
      repo.failure = null;
      await _tapText(tester, 'Retry');
      expect(repo.calls.last, 'list:g-personal');
      expect(find.text('Groceries'), findsOneWidget);
    });

    testWidgets('the groups list failing shows the error with Retry',
        (tester) async {
      final groups = MockGroupsRepository.failing(
          const GroupUnavailableFailure('The groups are unavailable.'));
      await _pump(tester, '/categories', const CategoriesPage(),
          groups: groups);
      expect(find.text('The groups are unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('unknown icon key and bad colour fall back, never crash',
        (tester) async {
      await _pumpList(tester, repo: _Weird());
      expect(drainOverflow(tester), 0);
      expect(find.text('Mystery'), findsOneWidget);
      expect(find.text('Plain'), findsOneWidget);
      expect(find.byIcon(Icons.category_rounded), findsNWidgets(2));
    });
  });

  group('Categories: roles', () {
    testWidgets('VIEWER is read only', (tester) async {
      final repo = MockCategoriesRepository();
      repo.roles['g-flat'] = GroupRole.admin;
      await repo.hide('g-flat', 'sys-groceries');
      repo.roles['g-flat'] = GroupRole.viewer;
      await _pumpList(tester, repo: repo, group: 'g-flat');
      expect(find.text('Viewer'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Hidden'), findsOneWidget);
      expect(find.text('Unhide'), findsNothing);
      expect(find.byTooltip('Add category'), findsNothing);
      expect(find.textContaining('Actions for'), findsNothing);
      expect(find.byType(BmButton), findsNothing);
    });

    testWidgets('EDITOR can write', (tester) async {
      await _pumpList(tester, group: 'g-business');
      expect(find.text('Editor'), findsOneWidget);
      expect(find.byTooltip('Add category'), findsOneWidget);
      expect(find.byTooltip('Actions for Groceries'), findsOneWidget);
    });

    testWidgets('group switcher changes the group', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      expect(find.text('Personal'), findsOneWidget);
      await _tapText(tester, 'Personal');
      expect(find.text('Choose a group'), findsOneWidget);
      await _tapText(tester, 'Acme Expenses');
      expect(repo.calls.last, 'list:g-business');
      expect(find.text('Editor'), findsOneWidget);
    });

    testWidgets('a single group has no switcher', (tester) async {
      final groups = MockGroupsRepository(groups: <Group>[mockGroups().first]);
      await _pump(tester, '/categories', const CategoriesPage(), groups: groups);
      await tester.tap(find.text('Personal'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Choose a group'), findsNothing);
    });
  });

  group('Categories: actions', () {
    testWidgets('hide from the menu, then Unhide from the row', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      await _menu(tester, 'Groceries', 'Hide');
      expect(repo.calls, contains('hide:$_p:sys-groceries'));
      expect(find.text('Hidden'), findsOneWidget);
      expect(find.text('Groceries is hidden in this group.'), findsOneWidget);
      await _tapText(tester, 'Unhide');
      expect(repo.calls, contains('unhide:$_p:sys-groceries'));
      expect(find.text('Hidden'), findsNothing);
    });

    testWidgets('a hidden parent dims its children and offers Unhide once',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.hide(_p, 'sys-groceries');
      await _pumpList(tester, repo: repo);
      await _expandAll(tester);
      expect(find.text('Hidden'), findsOneWidget);
      expect(find.text('Unhide'), findsOneWidget);
      expect(find.text('Milk & dairy'), findsOneWidget);
    });

    testWidgets('system categories have no Archive or Delete',
        (tester) async {
      await _pumpList(tester);
      await tester.tap(find.byTooltip('Actions for Groceries'));
      await tester.pumpAndSettle();
      expect(find.text('Edit name, icon and colour'), findsOneWidget);
      expect(find.text('Add sub-category'), findsOneWidget);
      expect(find.text('Hide'), findsOneWidget);
      expect(find.text('Archive'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('a sub-category has no Add sub-category', (tester) async {
      await _pumpList(tester);
      await _expandAll(tester);
      await tester.tap(find.byTooltip('Actions for Rent'));
      await tester.pumpAndSettle();
      expect(find.text('Add sub-category'), findsNothing);
      expect(find.text('Hide'), findsOneWidget);
    });

    testWidgets('Edit opens the icon manager route with the id',
        (tester) async {
      await _pumpList(tester);
      await _menu(tester, 'Groceries', 'Edit name, icon and colour');
      expect(find.text('ROUTE:/categories/:id/edit'), findsOneWidget);
    });

    testWidgets('archive a custom category, see it behind the toggle, restore',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await _pumpList(tester, repo: repo);
      expect(find.text('Pets'), findsOneWidget);
      await _menu(tester, 'Pets', 'Archive');
      expect(repo.calls, contains('archive:$_p:c-new-1'));
      expect(find.text('Pets'), findsNothing);
      expect(find.text('ARCHIVED'), findsNothing);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('ARCHIVED'), findsOneWidget);
      expect(find.text('Pets'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget); // the tag

      await _tapText(tester, 'Restore');
      expect(repo.calls, contains('restore:$_p:c-new-1'));
      expect(find.text('Pets is restored.'), findsOneWidget);
      expect(find.text('Pets'), findsOneWidget);
      expect(find.text('Archived'), findsNothing);
    });

    testWidgets('archived section says when there is nothing', (tester) async {
      await _pumpList(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('No archived expense categories.'), findsOneWidget);
    });

    testWidgets('archived sub-category of an active parent is listed with it',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p,
          name: 'Eggs', type: CategoryType.expense, parentId: 'sys-groceries');
      await repo.archive(_p, 'c-new-1');
      await _pumpList(tester, repo: repo);
      expect(find.text('Eggs'), findsNothing);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Eggs'), findsOneWidget);
      expect(find.text('In Groceries'), findsOneWidget);
    });

    testWidgets('archive with sub-categories shows the 409 message',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await repo.create(_p,
          name: 'Puppy', type: CategoryType.expense, parentId: 'c-new-1');
      await _pumpList(tester, repo: repo);
      await _menu(tester, 'Pets', 'Archive');
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(find.text('This category has sub-categories. Archive or move them first'),
          findsOneWidget);
    });

    testWidgets('delete asks first; Cancel changes nothing', (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await _pumpList(tester, repo: repo);
      await _menu(tester, 'Pets', 'Delete');
      expect(find.text('Delete Pets?'), findsOneWidget);
      await _tapText(tester, 'Cancel');
      expect(repo.calls.where((c) => c.startsWith('delete')), isEmpty);
      expect(find.text('Pets'), findsOneWidget);
    });

    testWidgets('delete succeeds for an unused category', (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await _pumpList(tester, repo: repo);
      await _menu(tester, 'Pets', 'Delete');
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('delete:$_p:c-new-1'));
      expect(find.text('Pets is deleted.'), findsOneWidget);
      expect(find.text('Expense · 4'), findsOneWidget);
    });

    testWidgets('delete of a used category shows the server 409 message',
        (tester) async {
      final repo = MockCategoriesRepository(inUse: <String>{'c-new-1'});
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await _pumpList(tester, repo: repo);
      await _menu(tester, 'Pets', 'Delete');
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(
          find.text(
              'This category is used by transactions, budgets or plans. Archive it instead'),
          findsOneWidget);
      await _tapText(tester, 'OK');
      expect(find.text('Pets'), findsOneWidget);
    });

    testWidgets('403 on an action: role changed dialog', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      repo.failure = const CategoryForbiddenFailure(
          'You do not have permission to do this in this group');
      await _menu(tester, 'Groceries', 'Hide');
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.textContaining('Your role may have changed.'),
          findsOneWidget);
    });

    testWidgets('404 category on an action: refreshed with a message',
        (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      repo.failure = const CategoryNotFoundFailure('Category not found');
      await _menu(tester, 'Groceries', 'Hide');
      expect(find.text('That category no longer exists. The list was refreshed.'),
          findsOneWidget);
    });

    testWidgets('404 group on an action: back to the personal group',
        (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo, group: 'g-family');
      repo.failure = const CategoryNotFoundFailure('Group not found');
      await _menu(tester, 'Groceries', 'Hide');
      expect(find.text('That group is no longer available to you.'),
          findsWidgets);
    });

    testWidgets('network error on an action: snack bar', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      repo.failure = const CategoryUnavailableFailure('No connection.');
      await _menu(tester, 'Groceries', 'Hide');
      expect(find.text('No connection.'), findsOneWidget);
    });
  });

  group('Categories: add form', () {
    testWidgets('validates like the backend, then saves', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Save Category');
      expect(find.text('Enter a category name.'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'x' * 101);
      await _tapText(tester, 'Save Category');
      expect(find.text('Name must be at most 100 characters.'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('create')), isEmpty);

      await tester.enterText(find.byType(EditableText).first, '  Pets  ');
      await tester.ensureVisible(find.byIcon(Icons.local_cafe_rounded));
      await tester.tap(find.byIcon(Icons.local_cafe_rounded));
      await tester.pump();
      await _tapText(tester, 'Save Category');
      expect(repo.calls, contains('create:$_p:Pets:EXPENSE:-'));
      final pets = (await repo.list(_p)).ofType(CategoryType.expense).last;
      expect(pets.name, 'Pets', reason: 'trimmed');
      expect(pets.icon, 'local_cafe');
      expect(pets.color, '#6C2EFA', reason: 'first swatch preselected');
      expect(find.text('Save Category'), findsNothing);
      expect(find.text('Added Pets.'), findsOneWidget);
      expect(find.text('Pets'), findsOneWidget);
    });

    testWidgets('the Income type and a parent of that type', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Income');
      await tester.enterText(find.byType(EditableText).first, 'Tips');
      await _tapText(tester, 'Save Category');
      expect(repo.calls, contains('create:$_p:Tips:INCOME:-'));
      // the new category lands on the Income tab
      expect(find.text('Tips'), findsOneWidget);
      expect(find.text('Income · 3'), findsOneWidget);
    });

    testWidgets('a duplicate name shows the server 409 under the name',
        (tester) async {
      await _pumpList(tester);
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, 'groceries');
      await _tapText(tester, 'Save Category');
      expect(find.text("A category named 'groceries' already exists here"),
          findsOneWidget);
      expect(find.text('Save Category'), findsOneWidget);
    });

    testWidgets('Add sub-category presets the parent and its type',
        (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      await _tapText(tester, 'Income · 2');
      await _menu(tester, 'Salary', 'Add sub-category');
      expect(find.text('ADD SUB-CATEGORY'), findsOneWidget);
      expect(find.textContaining('has the type of its parent'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'Arrears');
      await _tapText(tester, 'Save Category');
      expect(repo.calls, contains('create:$_p:Arrears:INCOME:sys-salary'));
      expect(find.text('Arrears'), findsOneWidget);
    });

    testWidgets('Cancel closes the form', (tester) async {
      await _pumpList(tester);
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Cancel');
      expect(find.text('Save Category'), findsNothing);
      expect(find.text('Groceries'), findsOneWidget);
    });

    testWidgets('403 while saving: dialog, form stays', (tester) async {
      final repo = MockCategoriesRepository();
      await _pumpList(tester, repo: repo);
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, 'Pets');
      repo.failure = const CategoryForbiddenFailure(
          'You do not have permission to do this in this group');
      await _tapText(tester, 'Save Category');
      expect(find.text('Not allowed'), findsOneWidget);
    });
  });

  group('Categories: layout', () {
    for (final light in <bool>[false, true]) {
      for (final s in <(Size, double)>[
        (const Size(320, 568), 2.0),
        (const Size(360, 740), 1.0),
        (const Size(360, 740), 2.0),
      ]) {
        testWidgets(
            'no overflow at ${s.$1.width.toInt()}x${s.$1.height.toInt()}'
            ' @${s.$2} ${light ? 'light' : 'dark'} with hidden and archived rows',
            (tester) async {
          final repo = MockCategoriesRepository();
          await repo.hide(_p, 'sys-groceries');
          await repo.create(_p,
              name: 'A very long custom category name that wraps',
              type: CategoryType.expense);
          await repo.update(_p, 'sys-dining', displayName: 'Eating out and about town');
          await _pumpList(tester,
              repo: repo, size: s.$1, light: light, textScale: s.$2);
          await tester.scrollUntilVisible(find.byType(Switch), 200);
          await tester.tap(find.byType(Switch));
          await tester.pumpAndSettle();
          expect(drainOverflow(tester), 0);
        });
      }
    }

    testWidgets('renamed system category shows its default name',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.update(_p, 'sys-groceries', displayName: 'Food');
      await _pumpList(tester, repo: repo);
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Renamed from Groceries | 2 sub-categories'),
          findsOneWidget);
    });
  });

  group('Icon manager', () {
    Future<GoRouter> pumpEdit(
      WidgetTester tester,
      String id, {
      MockCategoriesRepository? repo,
      String? group,
      Size size = _big,
      bool light = false,
      double textScale = 1.0,
    }) =>
        _pump(tester, '/categories/$id/edit', IconManagerPage(categoryId: id),
            repo: repo,
            group: group,
            size: size,
            light: light,
            textScale: textScale);

    testWidgets('loading', (tester) async {
      final repo = _Gated();
      await _pump(
          tester, '/categories/x/edit', const IconManagerPage(categoryId: 'x'),
          repo: repo, settle: false);
      await tester.pump();
      await tester.pump();
      expect(find.byType(BmLoading), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets('shows the real category, Colour before Icon'
          ' (${light ? 'light' : 'dark'})', (tester) async {
        await pumpEdit(tester, 'sys-groceries', light: light);
        expect(drainOverflow(tester), 0);
        expect(find.text('Edit category'), findsOneWidget);
        expect(_label('Groceries'), findsOneWidget); // preview
        expect(find.text('Preview | Default category'), findsOneWidget);
        expect(find.text('COLOUR'), findsOneWidget);
        expect(find.text('ICON'), findsOneWidget);
        expect(tester.getTopLeft(find.text('COLOUR')).dy,
            lessThan(tester.getTopLeft(find.text('ICON')).dy));
        expect(find.text('Use this icon'), findsOneWidget);
        // exactly the 18 backend icons, the current one selected
        final h = tester.ensureSemantics();
        expect(find.bySemanticsLabel(RegExp(r'^(?!Use this).* icon(, selected)?$')),
            findsNWidgets(18));
        expect(find.bySemanticsLabel('Shopping cart icon, selected'),
            findsOneWidget);
        expect(find.bySemanticsLabel('Green, selected'), findsOneWidget);
        h.dispose();
      });
    }

    testWidgets('a sub-category shows its parent', (tester) async {
      await pumpEdit(tester, 'sys-milk');
      expect(find.text('Preview | Default category | In Groceries'),
          findsOneWidget);
    });

    testWidgets('Use this icon on a system category saves the override',
        (tester) async {
      final repo = MockCategoriesRepository();
      final h = tester.ensureSemantics();
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      await tester.tap(find.byIcon(Icons.local_cafe_rounded));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Red'));
      await tester.pump();
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      final c = (await repo.list(_p)).find('sys-groceries')!;
      expect(c.icon, 'local_cafe');
      expect(c.color, '#EF4444');
      expect(c.overridden, isTrue);
      expect(c.name, 'Groceries');
      expect(find.text('Category updated.'), findsOneWidget);
      expect(find.text('ROUTE:/categories'), findsOneWidget); // no stack: list
      h.dispose();
    });

    testWidgets('renaming a system category saves displayName',
        (tester) async {
      final repo = MockCategoriesRepository();
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'Food');
      await tester.pump();
      expect(_label('Food'), findsOneWidget, reason: 'live preview');
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      final c = (await repo.list(_p)).find('sys-groceries')!;
      expect(c.name, 'Food');
      expect(c.defaultName, 'Groceries');
      expect(c.isRenamed, isTrue);
    });

    testWidgets('typing the default name back clears the override',
        (tester) async {
      final repo = MockCategoriesRepository();
      await repo.update(_p, 'sys-groceries', displayName: 'Food');
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      expect(find.text('Default name: Groceries'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'Groceries');
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      final c = (await repo.list(_p)).find('sys-groceries')!;
      expect(c.name, 'Groceries');
      expect(c.overridden, isFalse);
    });

    testWidgets('a custom category is edited itself', (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p,
          name: 'Pets', type: CategoryType.expense, icon: 'home');
      await pumpEdit(tester, 'c-new-1', repo: repo);
      expect(find.text('Preview'), findsOneWidget);
      expect(find.text('Reset to default'), findsNothing);
      await tester.enterText(find.byType(EditableText).first, 'Pet care');
      await tester.tap(find.byIcon(Icons.bolt_rounded));
      await tester.pump();
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      final c = (await repo.list(_p)).find('c-new-1')!;
      expect(c.name, 'Pet care');
      expect(c.icon, 'bolt');
      expect(c.isSystem, isFalse);
    });

    testWidgets('Reset to default clears the override', (tester) async {
      final repo = MockCategoriesRepository();
      await repo.update(_p, 'sys-groceries',
          displayName: 'Food', icon: 'bolt', color: '#EF4444');
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      await tester.ensureVisible(find.text('Reset to default'));
      await tester.tap(find.text('Reset to default'));
      await tester.pumpAndSettle();
      final c = (await repo.list(_p)).find('sys-groceries')!;
      expect(c.overridden, isFalse);
      expect(c.name, 'Groceries');
      expect(c.icon, 'shopping_cart');
      expect(c.color, '#10B981');
    });

    testWidgets('nothing changed: no call, just back', (tester) async {
      final repo = MockCategoriesRepository();
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c.startsWith('update')), isEmpty);
      expect(find.text('No changes to save.'), findsOneWidget);
      expect(find.text('ROUTE:/categories'), findsOneWidget);
    });

    testWidgets('blank name is caught before the call', (tester) async {
      final repo = MockCategoriesRepository();
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      await tester.enterText(find.byType(EditableText).first, '   ');
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a category name.'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('update')), isEmpty);
    });

    testWidgets('a taken name shows the server 409 under the name',
        (tester) async {
      await pumpEdit(tester, 'sys-groceries');
      await tester.enterText(find.byType(EditableText).first, 'Dining out');
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      expect(find.text("A category named 'Dining out' already exists here"),
          findsOneWidget);
      expect(find.text('Use this icon'), findsOneWidget, reason: 'stays');
    });

    testWidgets('search filters the icons', (tester) async {
      await pumpEdit(tester, 'sys-groceries');
      await tester.enterText(find.byType(EditableText).at(1), 'cafe');
      await tester.pump();
      expect(find.byIcon(Icons.local_cafe_rounded), findsOneWidget);
      expect(find.byIcon(Icons.flight_rounded), findsNothing);
      await tester.enterText(find.byType(EditableText).at(1), 'zzz');
      await tester.pump();
      expect(find.text('No icon matches "zzz".'), findsOneWidget);
    });

    testWidgets('VIEWER sees the category but cannot save', (tester) async {
      await pumpEdit(tester, 'sys-groceries', group: 'g-flat');
      expect(find.textContaining('view-only'), findsOneWidget);
      final b = tester.widget<BmButton>(find.byType(BmButton).first);
      expect(b.onPressed, isNull);
    });

    testWidgets('archived category cannot be edited', (tester) async {
      final repo = MockCategoriesRepository();
      await repo.create(_p, name: 'Pets', type: CategoryType.expense);
      await repo.archive(_p, 'c-new-1');
      await pumpEdit(tester, 'c-new-1', repo: repo);
      expect(find.textContaining('archived'), findsOneWidget);
      final b = tester.widget<BmButton>(find.byType(BmButton).first);
      expect(b.onPressed, isNull);
    });

    testWidgets('unknown id: not found, back to the list', (tester) async {
      await pumpEdit(tester, 'nope');
      expect(find.text('Category not found'), findsOneWidget);
      await _tapText(tester, 'Back to categories');
      expect(find.text('ROUTE:/categories'), findsOneWidget);
    });

    testWidgets('403 on save: dialog', (tester) async {
      final repo = MockCategoriesRepository();
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      repo.failure = const CategoryForbiddenFailure(
          'You do not have permission to do this in this group');
      await tester.tap(find.byIcon(Icons.bolt_rounded));
      await tester.pump();
      await tester.tap(find.text('Use this icon'));
      await tester.pumpAndSettle();
      expect(find.text('Not allowed'), findsOneWidget);
    });

    testWidgets('load error with Retry', (tester) async {
      final repo = MockCategoriesRepository.failing(
          const CategoryUnavailableFailure('Server is down.'));
      await pumpEdit(tester, 'sys-groceries', repo: repo);
      expect(find.text('Server is down.'), findsOneWidget);
      repo.failure = null;
      await _tapText(tester, 'Retry');
      expect(find.text('Use this icon'), findsOneWidget);
    });

    testWidgets('unknown icon from the server falls back in the preview',
        (tester) async {
      await pumpEdit(tester, 'w', repo: _Weird());
      expect(drainOverflow(tester), 0);
      expect(find.text('Mystery'), findsWidgets);
      expect(find.byIcon(Icons.category_rounded), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets('no overflow at 320x568 @2.0 ${light ? 'light' : 'dark'}',
          (tester) async {
        await pumpEdit(tester, 'sys-groceries',
            size: const Size(320, 568), textScale: 2.0, light: light);
        expect(drainOverflow(tester), 0);
      });
    }
  });
}
