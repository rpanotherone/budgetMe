import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

void main() {
  late LocalHarness h;
  setUp(() async => h = await LocalHarness.create());
  tearDown(() => h.close());

  Future<CategoryList> tree({bool hidden = false, bool archived = false, CategoryType? type}) =>
      h.categories.list(h.group,
          includeHidden: hidden, includeArchived: archived, type: type);

  Matcher throwsConflict([String? part]) => throwsA(isA<CategoryConflictFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));
  Matcher throwsValidation([String? part]) => throwsA(isA<CategoryValidationFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));

  test('seeded default tree: 15 expense and 6 income parents, backend ids and order', () async {
    final l = await tree();
    expect(l.countOf(CategoryType.expense), 15);
    expect(l.countOf(CategoryType.income), 6);
    final housing = l.ofType(CategoryType.expense).first;
    expect(housing.name, 'Housing & rent');
    expect(housing.id, h.sys('expense.housing'));
    expect(housing.isSystem, isTrue);
    expect(housing.childCount, 3);
    expect(housing.children.map((c) => c.name), <String>['Rent', 'Maintenance & repairs', 'Furniture & appliances']);
    // ids are md5('budgetme.category.<key>') as in the Postgres seed
    final other = await LocalHarness.create();
    expect(other.sys('expense.groceries'), h.sys('expense.groceries'));
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$').hasMatch(housing.id), isTrue);
    await other.close();
    final total = l.categories.fold<int>(0, (s, c) => s + 1 + c.children.length);
    expect(total, 72);
    expect((await tree(type: CategoryType.income)).categories.length, 6);
    expect((await tree(type: CategoryType.income)).countOf(CategoryType.expense), 15);
  });

  test('custom categories sort after system ones, alphabetically', () async {
    await h.categories.create(h.group, name: 'zebra', type: CategoryType.expense);
    await h.categories.create(h.group, name: 'Apple', type: CategoryType.expense);
    final names = (await tree()).ofType(CategoryType.expense).map((c) => c.name).toList();
    expect(names.sublist(names.length - 2), <String>['Apple', 'zebra']);
    expect(names.first, 'Housing & rent');
  });

  test('sibling names are unique, case-insensitive, system names included', () async {
    await expectLater(
        h.categories.create(h.group, name: 'groceries', type: CategoryType.expense), throwsConflict("already exists"));
    final a = await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense);
    await expectLater(h.categories.create(h.group, name: ' PETS ', type: CategoryType.expense), throwsConflict());
    // same name under another parent or in the other type is fine
    await h.categories.create(h.group, name: 'Pets', type: CategoryType.income);
    await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense, parentId: h.sys('expense.groceries'));
    expect(a.type, CategoryType.expense);
  });

  test('depth, type and parent rules', () async {
    await expectLater(
        h.categories.create(h.group, name: 'Deep', type: CategoryType.expense, parentId: h.sys('expense.groceries.milk_dairy')),
        throwsValidation('two levels'));
    await expectLater(
        h.categories.create(h.group, name: 'Wrong', type: CategoryType.income, parentId: h.sys('expense.groceries')),
        throwsValidation('same type'));
    await expectLater(
        h.categories.create(h.group, name: 'Ghost', type: CategoryType.expense, parentId: 'nope'),
        throwsA(isA<CategoryNotFoundFailure>().having((e) => e.message, 'm', 'Parent category not found')));
    final p = await h.categories.create(h.group, name: 'Parent', type: CategoryType.expense);
    final k = await h.categories.create(h.group, name: 'Kid', type: CategoryType.expense, parentId: p.id);
    expect(k.parentId, p.id);
    // a category with children cannot move under another parent
    final q = await h.categories.create(h.group, name: 'Another', type: CategoryType.expense);
    await expectLater(h.categories.update(h.group, p.id, parentId: q.id), throwsConflict('sub-categories'));
    await expectLater(h.categories.update(h.group, k.id, parentId: k.id), throwsValidation());
    final moved = await h.categories.update(h.group, k.id, parentId: q.id);
    expect(moved.parentId, q.id);
    final top = await h.categories.update(h.group, k.id, makeTopLevel: true);
    expect(top.parentId, isNull);
    await expectLater(h.categories.update(h.group, k.id, parentId: q.id, makeTopLevel: true), throwsValidation('either'));
  });

  test('validation: name, icon, colour, empty patch', () async {
    await expectLater(h.categories.create(h.group, name: '   ', type: CategoryType.expense), throwsValidation('blank'));
    await expectLater(h.categories.create(h.group, name: 'x' * 101, type: CategoryType.expense), throwsValidation('size'));
    await expectLater(h.categories.create(h.group, name: 'A', type: CategoryType.expense, icon: 'Home'), throwsValidation('icon'));
    await expectLater(h.categories.create(h.group, name: 'A', type: CategoryType.expense, color: 'red'), throwsValidation('color'));
    final c = await h.categories.create(h.group, name: 'A', type: CategoryType.expense, icon: 'home', color: '#abcdef');
    expect(c.color, '#ABCDEF');
    await expectLater(h.categories.update(h.group, c.id), throwsValidation('Provide a field'));
    final cleared = await h.categories.update(h.group, c.id, icon: ' ', color: '');
    expect(cleared.icon, isNull);
    expect(cleared.color, isNull);
    await expectLater(h.categories.update(h.group, c.id, displayName: 'X'), throwsValidation('only for system'));
  });

  test('system categories: override, clear, rename does not free the old name', () async {
    final id = h.sys('expense.groceries');
    final o = await h.categories.update(h.group, id, displayName: 'Food', icon: 'restaurant', color: '#111111');
    expect(o.name, 'Food');
    expect(o.defaultName, 'Groceries');
    expect(o.overridden, isTrue);
    expect(o.isRenamed, isTrue);
    await expectLater(h.categories.create(h.group, name: 'Food', type: CategoryType.expense), throwsConflict());
    await expectLater(h.categories.create(h.group, name: 'Groceries', type: CategoryType.expense), throwsConflict());
    await expectLater(h.categories.update(h.group, id, name: 'X'), throwsValidation('System categories'));
    await expectLater(h.categories.update(h.group, id, parentId: 'x'), throwsValidation());
    final back = await h.categories.update(h.group, id, displayName: '', icon: '', color: '');
    expect(back.overridden, isFalse);
    expect(back.name, 'Groceries');
    expect(back.icon, 'shopping_cart');
    // renaming into a sibling's name is a conflict
    await expectLater(h.categories.update(h.group, id, displayName: 'dining out'), throwsConflict());
  });

  test('hide and unhide (a hidden parent takes its children)', () async {
    final id = h.sys('expense.groceries');
    final hidden = await h.categories.hide(h.group, id);
    expect(hidden.hidden, isTrue);
    expect((await tree()).find(id), isNull);
    expect((await tree()).find(h.sys('expense.groceries.milk_dairy')), isNull);
    expect((await tree()).countOf(CategoryType.expense), 14);
    expect((await tree(hidden: true)).find(id)!.hidden, isTrue);
    expect((await tree(hidden: true)).countOf(CategoryType.expense), 15);
    await h.categories.hide(h.group, id); // idempotent
    expect((await h.categories.unhide(h.group, id)).hidden, isFalse);
    expect((await tree()).find(id), isNotNull);
    await h.categories.unhide(h.group, id); // idempotent
  });

  test('archive, restore and edit rules', () async {
    final p = await h.categories.create(h.group, name: 'P', type: CategoryType.expense);
    final k = await h.categories.create(h.group, name: 'K', type: CategoryType.expense, parentId: p.id);
    await expectLater(h.categories.archive(h.group, p.id), throwsConflict('sub-categories'));
    await expectLater(h.categories.archive(h.group, h.sys('expense.other')), throwsConflict('Hide'));
    final a = await h.categories.archive(h.group, k.id);
    expect(a.archived, isTrue);
    expect((await h.categories.archive(h.group, k.id)).archived, isTrue); // idempotent
    expect((await tree()).find(k.id), isNull);
    expect((await tree(archived: true)).find(k.id), isNotNull);
    expect((await tree()).find(p.id)!.childCount, 0);
    await expectLater(h.categories.update(h.group, k.id, name: 'K2'), throwsConflict('archived'));
    await h.categories.archive(h.group, p.id);
    await expectLater(h.categories.restore(h.group, k.id), throwsConflict('parent'));
    await h.categories.restore(h.group, p.id);
    // the name is taken while archived: restore needs it free
    await h.categories.create(h.group, name: 'K', type: CategoryType.expense, parentId: p.id);
    await expectLater(h.categories.restore(h.group, k.id), throwsConflict('already exists'));
    await expectLater(h.categories.restore(h.group, h.sys('expense.other')), throwsConflict());
    // an archived name can be reused
    final again = await h.categories.create(h.group, name: 'P2', type: CategoryType.expense);
    await h.categories.archive(h.group, again.id);
    await h.categories.create(h.group, name: 'P2', type: CategoryType.expense);
  });

  test('delete rules: system, children, in use (transaction, allocation), unused', () async {
    await expectLater(h.categories.delete(h.group, h.sys('expense.other')), throwsConflict('Hide'));
    final p = await h.categories.create(h.group, name: 'P', type: CategoryType.expense);
    final k = await h.categories.create(h.group, name: 'K', type: CategoryType.expense, parentId: p.id);
    await expectLater(h.categories.delete(h.group, p.id), throwsConflict('sub-categories'));
    await h.categories.archive(h.group, k.id);
    await expectLater(h.categories.delete(h.group, p.id), throwsConflict('sub-categories')); // archived ones count
    await h.categories.delete(h.group, k.id);
    expect((await tree(archived: true)).find(k.id), isNull);
    await h.categories.delete(h.group, p.id);

    final used = await h.categories.create(h.group, name: 'Used', type: CategoryType.expense);
    await h.transactions.create(h.group,
        type: CategoryType.expense, amountPaise: 5000, categoryId: used.id, date: DateTime(2026, 11, 3));
    await expectLater(h.categories.delete(h.group, used.id), throwsConflict('Archive it instead'));

    final budgeted = await h.categories.create(h.group, name: 'Budgeted', type: CategoryType.expense);
    final plan = await h.plans.create(h.group, month: const PlanMonth(2026, 12), totalPaise: 100000);
    await h.plans.upsertAllocation(h.group, plan.id, budgeted.id, amountPaise: 1000);
    await expectLater(h.categories.delete(h.group, budgeted.id), throwsConflict('Archive it instead'));
    await h.plans.deleteAllocation(h.group, plan.id, budgeted.id);
    await h.categories.delete(h.group, budgeted.id); // allocation gone: free to delete
  });

  test('unknown category and foreign group', () async {
    await expectLater(h.categories.hide(h.group, 'nope'),
        throwsA(isA<CategoryNotFoundFailure>().having((e) => e.message, 'm', 'Category not found')));
    await expectLater(h.categories.list('other-group'),
        throwsA(isA<CategoryNotFoundFailure>().having((e) => e.isGroupMissing, 'group', isTrue)));
  });

  test('every write is versioned, dirty and logged for sync', () async {
    final c = await h.categories.create(h.group, name: 'Logged', type: CategoryType.expense);
    await h.categories.update(h.group, c.id, name: 'Logged2');
    await h.categories.archive(h.group, c.id);
    final row = await (h.db.select(h.db.categories)..where((t) => t.id.equals(c.id))).getSingle();
    expect(row.version, 2);
    expect(row.dirty, isTrue);
    expect(row.createdAt, fixedNow().millisecondsSinceEpoch);
    final log = await h.db.select(h.db.changeLog).get();
    expect(log.where((l) => l.entityId == c.id).map((l) => l.op), <String>['insert', 'update', 'update']);
    // the seed is identical everywhere, so it is not pending
    final sys = await (h.db.select(h.db.categories)..where((t) => t.id.equals(h.sys('expense.other')))).getSingle();
    expect(sys.dirty, isFalse);
  });
}
