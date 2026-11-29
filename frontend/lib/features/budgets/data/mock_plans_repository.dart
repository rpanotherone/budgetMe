import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/features/budgets/data/plan_failure.dart';
import 'package:budgetme/features/budgets/data/plan_models.dart';
import 'package:budgetme/features/budgets/data/plans_repository.dart';
import 'package:budgetme/features/categories/data/categories_repository.dart';
import 'package:budgetme/features/categories/data/category_models.dart';
import 'package:budgetme/features/categories/data/mock_categories_repository.dart';
import 'package:budgetme/features/groups/data/group_models.dart';

class _Alloc {
  _Alloc(this.categoryId, this.amount, this.threshold);

  final String categoryId;
  int amount;
  int? threshold;
}

class _PlanRec {
  _PlanRec({
    required this.id,
    required this.groupId,
    required this.name,
    required this.month,
    required this.total,
  });

  final String id;
  final String groupId;
  String name;
  final PlanMonth month;
  int total;
  bool archived = false;
  final Map<String, _Alloc> allocations = <String, _Alloc>{};

  int get allocated => allocations.values.fold(0, (a, e) => a + e.amount);
}

String _inr(int paise) =>
    'INR ${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

/// In-memory [PlansRepository] that follows the server rules in docs/plans/PLANS_API.md (roles per group, one active
/// plan per month, total vs allocations, parent and child overlap, archived plans read only, copy previous month,
/// summary with roll-up and exact status). Category names, icons and colours come from a [CategoriesRepository]
/// (default: [MockCategoriesRepository]). It is the test double for widget tests and never used by the running app.
class MockPlansRepository implements PlansRepository {
  MockPlansRepository({
    Map<String, GroupRole>? roles,
    CategoriesRepository? categories,
    Map<String, int>? spentPaise,
    Set<PlanMonth>? monthsWithTransactions,
    this.failure,
    bool seeded = true,
    PlanMonth seedMonth = const PlanMonth(2026, 10),
    String seedGroupId = 'g-personal',
  })  : roles = roles ?? mockCategoryRoles(),
        categories = categories ?? MockCategoriesRepository(),
        spentPaise = spentPaise ?? <String, int>{},
        monthsWithTransactions = monthsWithTransactions ?? <PlanMonth>{} {
    if (seeded) _seed(seedGroupId, seedMonth, spentPaise == null);
  }

  /// A repository whose every call throws [failure].
  MockPlansRepository.failing(PlanFailure this.failure)
      : roles = mockCategoryRoles(),
        categories = MockCategoriesRepository(),
        spentPaise = <String, int>{},
        monthsWithTransactions = <PlanMonth>{};

  /// My role per group id; a group that is not here is `Group not found` (outsider).
  final Map<String, GroupRole> roles;
  final CategoriesRepository categories;

  /// Expense spent per category id, counted in every plan (tests set what they need).
  final Map<String, int> spentPaise;

  /// Months whose plan has transactions (delete answers 409).
  final Set<PlanMonth> monthsWithTransactions;

  /// When set, every call throws it.
  PlanFailure? failure;

  /// Calls received, e.g. `create:g-personal:2026-11`; for assertions.
  final List<String> calls = <String>[];

  /// Bodies of the writes, for assertions (`replace` records the totalPaise and the draft list).
  int? lastReplaceTotalPaise;
  List<AllocationDraft> lastReplace = const <AllocationDraft>[];

  static const String groupMissing = 'Group not found';
  static const String noPlanMessage = 'No plan for this month';

  final List<_PlanRec> _plans = <_PlanRec>[];
  int _seq = 0;

  void _seed(String groupId, PlanMonth month, bool seedSpend) {
    final p = _PlanRec(
      id: 'plan-${++_seq}',
      groupId: groupId,
      name: '${month.label} budget',
      month: month,
      total: 6000000,
    );
    p.allocations['sys-dining'] = _Alloc('sys-dining', 1000000, null);
    p.allocations['sys-groceries'] = _Alloc('sys-groceries', 1000000, null);
    p.allocations['sys-transport'] = _Alloc('sys-transport', 850000, 75);
    p.allocations['sys-housing'] = _Alloc('sys-housing', 1000000, 90);
    _plans.add(p);
    if (seedSpend) {
      spentPaise.addAll(<String, int>{
        'sys-dining': 920000,
        'sys-groceries': 650000,
        'sys-transport': 890000,
        'sys-housing': 400000,
      });
    }
  }

  void _enter(String call) {
    calls.add(call);
    final f = failure;
    if (f != null) throw f;
  }

  GroupRole _role(String groupId) {
    final r = roles[groupId];
    if (r == null) throw const PlanNotFoundFailure(groupMissing);
    return r;
  }

  void _writer(String groupId) {
    if (!_role(groupId).canWrite) {
      throw const PlanForbiddenFailure(
          'You do not have permission to do this in this group');
    }
  }

  _PlanRec _find(String groupId, String planId) {
    _role(groupId);
    for (final p in _plans) {
      if (p.id == planId && p.groupId == groupId) return p;
    }
    throw const PlanNotFoundFailure('Plan not found');
  }

  _PlanRec? _active(String groupId, PlanMonth month) {
    for (final p in _plans) {
      if (p.groupId == groupId && p.month == month && !p.archived) return p;
    }
    return null;
  }

  void _writable(_PlanRec p) {
    if (p.archived) {
      throw const PlanConflictFailure(
          'This plan is archived and read only. Restore it first');
    }
  }

  Plan _plan(_PlanRec p, {int? copied, int? skipped}) => Plan(
        id: p.id,
        groupId: p.groupId,
        name: p.name,
        month: p.month,
        totalPaise: p.total,
        allocatedPaise: p.allocated,
        allocationCount: p.allocations.length,
        archived: p.archived,
        copiedAllocations: copied,
        skippedAllocations: skipped,
      );

  Future<CategoryList> _cats(String groupId) => categories.list(groupId,
      includeHidden: true, includeArchived: true);

  Allocation _allocation(_PlanRec p, _Alloc a, CategoryList cats) {
    final c = cats.find(a.categoryId);
    return Allocation(
      id: 'al-${p.id}-${a.categoryId}',
      planId: p.id,
      categoryId: a.categoryId,
      parentCategoryId: c?.parentId,
      categoryName: c?.name ?? 'Category',
      categoryIcon: c?.icon,
      categoryColor: c?.color,
      categoryArchived: c?.archived ?? false,
      categoryHidden: c?.hidden ?? false,
      amountPaise: a.amount,
      alertThresholdPct: a.threshold ?? defaultAlertThreshold,
    );
  }

  AllocationList _allocationList(_PlanRec p, CategoryList cats) {
    final sorted = p.allocations.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return AllocationList(
      planId: p.id,
      totalPaise: p.total,
      allocatedPaise: p.allocated,
      allocations: <Allocation>[
        for (final a in sorted) _allocation(p, a, cats),
      ],
    );
  }

  void _validateTotal(int total) {
    if (total < 0 || total > maxTotalPaise) {
      throw const PlanValidationFailure(
          'totalAmount must be between 0 and 100000000.00');
    }
  }

  void _validateAmount(int amount) {
    if (amount <= 0 || amount > maxAllocationPaise) {
      throw const PlanValidationFailure(
          'amount must be greater than 0 and at most 10000000.00');
    }
  }

  void _validateThreshold(int? t) {
    if (t != null && !budgetAlertThresholds.contains(t)) {
      throw const PlanValidationFailure(
          'alertThresholdPct must be 75, 80 or 90');
    }
  }

  /// Category scope, type and parent/child rules for a whole set of category ids (the final allocation set).
  void _checkSet(Iterable<String> ids, CategoryList cats,
      {Iterable<String> existing = const <String>[]}) {
    final set = ids.toSet();
    for (final id in set) {
      final c = cats.find(id);
      if (c == null) throw const PlanNotFoundFailure('Category not found');
      if (c.type != CategoryType.expense) {
        throw const PlanValidationFailure(
            'Only expense categories can be budgeted');
      }
      if (!existing.contains(id) && (c.archived || c.hidden)) {
        throw PlanConflictFailure(
            "'${c.name}' is archived or hidden. Restore or unhide it first");
      }
    }
    for (final id in set) {
      final c = cats.find(id)!;
      final pid = c.parentId;
      if (pid != null && set.contains(pid)) {
        final parent = cats.find(pid)!;
        throw PlanConflictFailure(
            "'${parent.name}' and its sub-category '${c.name}' cannot both have an allocation in the same plan. Keep only one of them");
      }
    }
  }

  void _checkSum(int allocated, int total) {
    if (allocated > total) {
      throw PlanConflictFailure(
          'The allocations (${_inr(allocated)}) would be more than the plan total (${_inr(total)}). Raise the total or lower an allocation');
    }
  }

  @override
  Future<List<Plan>> list(String groupId,
      {PlanMonth? month, bool includeArchived = false}) async {
    _enter('list:$groupId:${month ?? '-'}:$includeArchived');
    _role(groupId);
    final rows = <_PlanRec>[
      for (final p in _plans)
        if (p.groupId == groupId &&
            (month == null || p.month == month) &&
            (includeArchived || !p.archived))
          p,
    ]..sort((a, b) {
        final c = b.month.compareTo(a.month);
        if (c != 0) return c;
        return (a.archived ? 1 : 0).compareTo(b.archived ? 1 : 0);
      });
    return <Plan>[for (final p in rows) _plan(p)];
  }

  @override
  Future<Plan> create(String groupId,
      {required PlanMonth month,
      int? totalPaise,
      String? name,
      bool copyFromPrevious = false}) async {
    _enter('create:$groupId:${month.period}${copyFromPrevious ? ':copy' : ''}');
    _writer(groupId);
    if (!month.isSupported) {
      throw const PlanValidationFailure(
          'year and month must be between 2020-01 and 2100-12');
    }
    if (totalPaise != null) _validateTotal(totalPaise);
    final trimmed = name?.trim();
    if (trimmed != null && (trimmed.isEmpty || trimmed.length > 100)) {
      throw const PlanValidationFailure('name must be 1 to 100 characters');
    }
    if (_active(groupId, month) != null) {
      throw const PlanConflictFailure(
          'This group already has a plan for this month. Archive it first');
    }
    _PlanRec? source;
    if (copyFromPrevious) {
      source = _active(groupId, month.previous);
      if (source == null) {
        throw const PlanNotFoundFailure(
            'There is no plan for the previous month to copy from');
      }
      if (totalPaise != null && totalPaise < source.allocated) {
        _checkSum(source.allocated, totalPaise);
      }
    }
    final p = _PlanRec(
      id: 'plan-${++_seq}',
      groupId: groupId,
      name: trimmed ?? '${month.label} budget',
      month: month,
      total: totalPaise ?? source?.total ?? 0,
    );
    var copied = 0;
    var skipped = 0;
    if (source != null) {
      final cats = await _cats(groupId);
      for (final a in source.allocations.values) {
        final c = cats.find(a.categoryId);
        if (c == null || c.archived || c.hidden) {
          skipped++;
          continue;
        }
        p.allocations[a.categoryId] =
            _Alloc(a.categoryId, a.amount, a.threshold);
        copied++;
      }
    }
    _plans.add(p);
    return _plan(p,
        copied: copyFromPrevious ? copied : null,
        skipped: copyFromPrevious ? skipped : null);
  }

  @override
  Future<Plan> get(String groupId, String planId) async {
    _enter('get:$groupId:$planId');
    return _plan(_find(groupId, planId));
  }

  @override
  Future<Plan> update(String groupId, String planId,
      {String? name, int? totalPaise}) async {
    _enter('update:$groupId:$planId');
    _writer(groupId);
    final p = _find(groupId, planId);
    if (name == null && totalPaise == null) {
      throw const PlanValidationFailure('Send a name or a totalAmount');
    }
    _writable(p);
    if (name != null) {
      final t = name.trim();
      if (t.isEmpty || t.length > 100) {
        throw const PlanValidationFailure('name must be 1 to 100 characters');
      }
      p.name = t;
    }
    if (totalPaise != null) {
      _validateTotal(totalPaise);
      if (totalPaise < p.allocated) {
        throw PlanConflictFailure(
            'The plan total (${_inr(totalPaise)}) cannot be less than what is already allocated (${_inr(p.allocated)}). Lower the allocations first');
      }
      p.total = totalPaise;
    }
    return _plan(p);
  }

  @override
  Future<Plan> archive(String groupId, String planId) async {
    _enter('archive:$groupId:$planId');
    _writer(groupId);
    final p = _find(groupId, planId)..archived = true;
    return _plan(p);
  }

  @override
  Future<Plan> restore(String groupId, String planId) async {
    _enter('restore:$groupId:$planId');
    _writer(groupId);
    final p = _find(groupId, planId);
    if (p.archived && _active(groupId, p.month) != null) {
      throw const PlanConflictFailure(
          'This group already has a plan for this month. Archive it first');
    }
    p.archived = false;
    return _plan(p);
  }

  @override
  Future<void> delete(String groupId, String planId) async {
    _enter('delete:$groupId:$planId');
    _writer(groupId);
    final p = _find(groupId, planId);
    if (monthsWithTransactions.contains(p.month)) {
      throw const PlanConflictFailure(
          'This plan has transactions and cannot be deleted. Archive it instead');
    }
    _plans.remove(p);
  }

  @override
  Future<AllocationList> allocations(String groupId, String planId) async {
    _enter('allocations:$groupId:$planId');
    final p = _find(groupId, planId);
    return _allocationList(p, await _cats(groupId));
  }

  @override
  Future<AllocationList> replaceAllocations(
    String groupId,
    String planId,
    List<AllocationDraft> allocations, {
    int? totalPaise,
  }) async {
    _enter('replace:$groupId:$planId');
    _writer(groupId);
    final p = _find(groupId, planId);
    _writable(p);
    lastReplaceTotalPaise = totalPaise;
    lastReplace = List<AllocationDraft>.of(allocations);
    if (allocations.length > 200) {
      throw const PlanValidationFailure('At most 200 allocations');
    }
    final ids = <String>{};
    for (final a in allocations) {
      if (!ids.add(a.categoryId)) {
        throw const PlanValidationFailure('A category appears twice');
      }
      _validateAmount(a.amountPaise);
      _validateThreshold(a.alertThresholdPct);
    }
    if (totalPaise != null) _validateTotal(totalPaise);
    final cats = await _cats(groupId);
    _checkSet(ids, cats, existing: p.allocations.keys);
    final sum = allocations.fold(0, (a, e) => a + e.amountPaise);
    _checkSum(sum, totalPaise ?? p.total);
    // all checks passed: apply atomically
    if (totalPaise != null) p.total = totalPaise;
    p.allocations
      ..clear()
      ..addEntries(<MapEntry<String, _Alloc>>[
        for (final a in allocations)
          MapEntry<String, _Alloc>(
              a.categoryId, _Alloc(a.categoryId, a.amountPaise, a.alertThresholdPct)),
      ]);
    return _allocationList(p, cats);
  }

  @override
  Future<Allocation> upsertAllocation(
    String groupId,
    String planId,
    String categoryId, {
    required int amountPaise,
    int? thresholdPct,
  }) async {
    _enter('upsert:$groupId:$planId:$categoryId');
    _writer(groupId);
    final p = _find(groupId, planId);
    _writable(p);
    _validateAmount(amountPaise);
    _validateThreshold(thresholdPct);
    final cats = await _cats(groupId);
    final next = <String>{...p.allocations.keys, categoryId};
    _checkSet(next, cats, existing: p.allocations.keys);
    final others = p.allocations.values
        .where((a) => a.categoryId != categoryId)
        .fold(0, (a, e) => a + e.amount);
    _checkSum(others + amountPaise, p.total);
    final a = p.allocations[categoryId] ?? _Alloc(categoryId, amountPaise, null);
    a
      ..amount = amountPaise
      ..threshold = thresholdPct;
    p.allocations[categoryId] = a;
    return _allocation(p, a, cats);
  }

  @override
  Future<Allocation> setThreshold(String groupId, String planId,
      String categoryId, int thresholdPct) async {
    _enter('threshold:$groupId:$planId:$categoryId');
    _writer(groupId);
    final p = _find(groupId, planId);
    _writable(p);
    if (!budgetAlertThresholds.contains(thresholdPct)) {
      throw const PlanValidationFailure(
          'alertThresholdPct must be 75, 80 or 90');
    }
    final a = p.allocations[categoryId];
    if (a == null) throw const PlanNotFoundFailure('Allocation not found');
    a.threshold = thresholdPct;
    return _allocation(p, a, await _cats(groupId));
  }

  @override
  Future<void> deleteAllocation(
      String groupId, String planId, String categoryId) async {
    _enter('deleteAllocation:$groupId:$planId:$categoryId');
    _writer(groupId);
    final p = _find(groupId, planId);
    _writable(p);
    if (p.allocations.remove(categoryId) == null) {
      throw const PlanNotFoundFailure('Allocation not found');
    }
  }

  Future<PlanSummary> _summary(_PlanRec p) async {
    final cats = await _cats(p.groupId);
    final rows = <CategorySpend>[];
    final sorted = p.allocations.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    for (final a in sorted) {
      final c = cats.find(a.categoryId);
      var spent = spentPaise[a.categoryId] ?? 0;
      if (c != null && c.isTopLevel) {
        for (final k in c.children) {
          spent += spentPaise[k.id] ?? 0;
        }
      }
      final t = a.threshold ?? defaultAlertThreshold;
      rows.add(CategorySpend(
        allocationId: 'al-${p.id}-${a.categoryId}',
        categoryId: a.categoryId,
        parentCategoryId: c?.parentId,
        categoryName: c?.name ?? 'Category',
        categoryIcon: c?.icon,
        categoryColor: c?.color,
        allocatedPaise: a.amount,
        spentPaise: spent,
        remainingPaise: a.amount - spent,
        percentUsed: a.amount <= 0 ? null : spent * 100 / a.amount,
        alertThresholdPct: t,
        status: budgetStatusFor(
            spentPaise: spent, allocatedPaise: a.amount, thresholdPct: t),
      ));
    }
    final totalSpent = spentPaise.values.fold(0, (a, e) => a + e);
    final inRows = rows.fold(0, (a, e) => a + e.spentPaise);
    return PlanSummary(
      plan: _plan(p),
      totalPaise: p.total,
      allocatedPaise: p.allocated,
      unallocatedPaise: p.total - p.allocated,
      spentPaise: totalSpent,
      remainingPaise: p.total - totalSpent,
      percentUsed: p.total <= 0 ? null : totalSpent * 100 / p.total,
      status: budgetStatusFor(spentPaise: totalSpent, allocatedPaise: p.total),
      spentOutsideAllocationsPaise: totalSpent - inRows,
      categories: rows,
    );
  }

  @override
  Future<PlanSummary> summary(String groupId, String planId) async {
    _enter('summary:$groupId:$planId');
    return _summary(_find(groupId, planId));
  }

  @override
  Future<PlanSummary> current(String groupId, {PlanMonth? month}) async {
    _enter('current:$groupId:${month ?? '-'}');
    _role(groupId);
    final m = month ?? const PlanMonth(2026, 10);
    final p = _active(groupId, m);
    if (p == null) throw const PlanNotFoundFailure(noPlanMessage);
    return _summary(p);
  }
}
