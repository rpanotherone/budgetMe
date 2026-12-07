import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:drift/drift.dart';

const String _planNotFound = 'Plan not found';
const String _categoryNotFound = 'Category not found';
const String _allocationNotFound = 'Allocation not found';
const String _monthTaken =
    'This group already has a plan for this month. Archive it first';
const String _noPrevious = 'There is no plan for the previous month to copy from';
const String _archivedEdit = 'This plan is archived. Restore it before editing it';
const String _archivedPlan = 'This plan is archived. Restore it before changing it';
const String _nothing = 'Provide a field to update';
const String _hasTransactions =
    'This plan has transactions and cannot be deleted. Archive it instead';
const String _expenseOnly = 'Only expense categories can be budgeted';
const String _duplicate = 'Each category can appear only once in a plan';
const String _categoryArchived = 'This category is archived and cannot get a new allocation';
const String _categoryHidden = 'This category is hidden and cannot get a new allocation';
const String _noPlan = 'No plan for this month';
const String _monthFormat = 'month must look like YYYY-MM (for example YYYY-MM)';

/// One spend line: [categoryId] is null for a transaction without a category.
class SpendRow {
  const SpendRow(this.categoryId, this.spentPaise);

  final String? categoryId;
  final int spentPaise;
}

/// Live EXPENSE transactions of [groupId] dated in `[start, end]` (ISO days), summed per category. Pre-plan and
/// post-plan spending of the month counts: the plan only defines the date range.
Future<List<SpendRow>> localSpendByCategory(
    AppDatabase db, String groupId, String start, String end) async {
  final rows = await db.customSelect(
    "SELECT category_id AS cid, SUM(amount_paise) AS spent FROM transactions "
    "WHERE group_id = ? AND type = 'EXPENSE' AND txn_date >= ? AND txn_date <= ? AND deleted_at IS NULL "
    'GROUP BY category_id',
    variables: <Variable>[
      Variable<String>(groupId),
      Variable<String>(start),
      Variable<String>(end),
    ],
  ).get();
  return <SpendRow>[
    for (final r in rows) SpendRow(r.read<String?>('cid'), r.read<int>('spent')),
  ];
}

/// `BudgetMath.percent`: spent * 100 / base, two decimals, half up. Null when [base] is 0.
double? localPercent(int spent, int base) {
  if (base == 0) return null;
  final hundredths = (spent * 10000 * 2 + base) ~/ (base * 2);
  return hundredths / 100;
}

/// `BudgetMath.status`.
BudgetStatus localStatus(int spent, int base, int thresholdPct) {
  if (spent > base) return BudgetStatus.over;
  if (spent * 100 >= base * thresholdPct && spent > 0) return BudgetStatus.nearing;
  return BudgetStatus.ok;
}

String _plain(int paise) =>
    '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

class _Desired {
  const _Desired(this.amount, this.threshold);

  final int amount;
  final int? threshold;
}

/// Plans and allocations on the device database. Port of the backend `PlanServiceImpl`, `AllocationServiceImpl` and
/// `BudgetSummaryServiceImpl` (docs/plans/PLANS_API.md). The owner is ADMIN: no role checks.
class LocalPlansRepository implements PlansRepository {
  LocalPlansRepository(this._db);

  final AppDatabase _db;

  Future<String> _group(String groupId) async {
    final own = await _db.groupId();
    if (own != groupId) throw const PlanNotFoundFailure('Group not found');
    return own;
  }

  // ---- validation -----------------------------------------------------------------------------------------------

  PlanMonth _validMonth(PlanMonth m) {
    if (!m.isSupported) {
      throw const PlanValidationFailure(
          'year and month must be between $minPlanYear-01 and $maxPlanYear-12');
    }
    return m;
  }

  int _validTotal(int paise) {
    if (paise < 0) throw const PlanValidationFailure('totalAmount must not be negative');
    if (paise > maxTotalPaise) {
      throw PlanValidationFailure(
          'totalAmount must not be more than ${_plain(maxTotalPaise)}');
    }
    return paise;
  }

  int _validAmount(int paise) {
    if (paise <= 0) throw const PlanValidationFailure('amount must be greater than 0');
    if (paise > maxAllocationPaise) {
      throw PlanValidationFailure(
          'amount must not be more than ${_plain(maxAllocationPaise)}');
    }
    return paise;
  }

  int? _validThreshold(int? t) {
    if (t != null && !budgetAlertThresholds.contains(t)) {
      throw const PlanValidationFailure('alertThresholdPct must be 75, 80 or 90');
    }
    return t;
  }

  String _name(String raw) {
    try {
      return normalizeName(raw, 'name');
    } on FormatException catch (e) {
      throw PlanValidationFailure(e.message);
    }
  }

  // ---- loading --------------------------------------------------------------------------------------------------

  Future<PlanRow> _loadPlan(String groupId, String planId) async {
    final row = await (_db.select(_db.plans)
          ..where((p) => p.id.equals(planId) & p.groupId.equals(groupId) & p.deletedAt.isNull()))
        .getSingleOrNull();
    if (row == null) throw const PlanNotFoundFailure(_planNotFound);
    return row;
  }

  Future<PlanRow?> _activeByMonth(String groupId, PlanMonth m) =>
      (_db.select(_db.plans)
            ..where((p) =>
                p.groupId.equals(groupId) &
                p.startDate.equals(monthStart(m.year, m.month)) &
                p.periodType.equals('MONTHLY') &
                p.archivedAt.isNull() &
                p.deletedAt.isNull()))
          .getSingleOrNull();

  /// Live allocations of a plan, biggest first (`order by allocated_amount desc, id`).
  Future<List<AllocationRow>> _allocationsOf(String planId) =>
      (_db.select(_db.budgetAllocations)
            ..where((a) => a.planId.equals(planId) & a.deletedAt.isNull())
            ..orderBy(<OrderClauseGenerator<$BudgetAllocationsTable>>[
              (a) => OrderingTerm.desc(a.amountPaise),
              (a) => OrderingTerm.asc(a.id),
            ]))
          .get();

  PlanMonth _monthOf(PlanRow p) => PlanMonth(
      int.parse(p.startDate.substring(0, 4)), int.parse(p.startDate.substring(5, 7)));

  Plan _toPlan(PlanRow p, List<AllocationRow> allocs, {int? copied, int? skipped}) {
    final sum = allocs.fold<int>(0, (s, a) => s + a.amountPaise);
    return Plan(
      id: p.id,
      groupId: p.groupId,
      name: p.name,
      currency: p.currency,
      month: _monthOf(p),
      totalPaise: p.totalPaise,
      allocatedPaise: sum,
      allocationCount: allocs.length,
      archived: p.archivedAt != null,
      copiedAllocations: copied,
      skippedAllocations: skipped,
    );
  }

  Future<Plan> _respond(String planId, {int? copied, int? skipped}) async {
    final p = await (_db.select(_db.plans)..where((t) => t.id.equals(planId))).getSingle();
    return _toPlan(p, await _allocationsOf(planId), copied: copied, skipped: skipped);
  }

  Future<void> _touchPlan(PlanRow p, PlansCompanion c) async {
    await (_db.update(_db.plans)..where((t) => t.id.equals(p.id))).write(c.copyWith(
      updatedAt: Value<int>(_db.nowMs()),
      version: Value<int>(p.version + 1),
      dirty: const Value<bool>(true),
    ));
    await _db.logChange('plan', p.id, 'update');
  }

  // ---- plans ----------------------------------------------------------------------------------------------------

  @override
  Future<List<Plan>> list(String groupId, {PlanMonth? month, bool includeArchived = false}) async {
    await _group(groupId);
    if (month != null) _validMonth(month);
    final rows = await (_db.select(_db.plans)
          ..where((p) {
            var cond = p.groupId.equals(groupId) & p.deletedAt.isNull();
            if (month != null) cond = cond & p.startDate.equals(monthStart(month.year, month.month));
            if (!includeArchived) cond = cond & p.archivedAt.isNull();
            return cond;
          }))
        .get();
    rows.sort((a, b) {
      final d = b.startDate.compareTo(a.startDate);
      if (d != 0) return d;
      final aa = a.archivedAt == null ? 0 : 1;
      final ba = b.archivedAt == null ? 0 : 1;
      return aa != ba ? aa.compareTo(ba) : a.id.compareTo(b.id);
    });
    final out = <Plan>[];
    for (final p in rows) {
      out.add(_toPlan(p, await _allocationsOf(p.id)));
    }
    return out;
  }

  @override
  Future<Plan> get(String groupId, String planId) async {
    await _group(groupId);
    final p = await _loadPlan(groupId, planId);
    return _respond(p.id);
  }

  @override
  Future<Plan> create(
    String groupId, {
    required PlanMonth month,
    int? totalPaise,
    String? name,
    bool copyFromPrevious = false,
  }) async {
    await _group(groupId);
    _validMonth(month);
    final cleanName = name == null || name.trim().isEmpty
        ? '${month.label.split(' ').first} ${month.year} budget'
        : _name(name);
    var total = totalPaise == null ? null : _validTotal(totalPaise);
    return _db.transaction(() async {
      if (await _activeByMonth(groupId, month) != null) {
        throw const PlanConflictFailure(_monthTaken);
      }
      PlanRow? previous;
      if (copyFromPrevious) {
        previous = await _activeByMonth(groupId, month.previous);
        if (previous == null) throw const PlanNotFoundFailure(_noPrevious);
        total ??= previous.totalPaise;
      }
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.plans).insert(PlansCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            name: cleanName,
            startDate: monthStart(month.year, month.month),
            endDate: monthEnd(month.year, month.month),
            totalPaise: Value<int>(total ?? 0),
          ));
      await _db.logChange('plan', id, 'insert');
      int? copied;
      int? skipped;
      if (previous != null) {
        final scope = await CategoryScope.load(_db);
        final wanted = <String, _Desired>{};
        var skip = 0;
        for (final a in await _allocationsOf(previous.id)) {
          final c = scope.find(a.categoryId);
          if (c == null || c.archived || scope.isHiddenDeep(c) || !c.isExpense) {
            skip++;
            continue;
          }
          wanted[c.id] = _Desired(a.amountPaise, a.alertThresholdPct);
        }
        if (wanted.isNotEmpty) {
          final plan = await (_db.select(_db.plans)..where((p) => p.id.equals(id))).getSingle();
          await _apply(plan, scope, wanted, replaceAll: false);
        }
        copied = wanted.length;
        skipped = skip;
      }
      return _respond(id, copied: copied, skipped: skipped);
    });
  }

  @override
  Future<Plan> update(String groupId, String planId, {String? name, int? totalPaise}) async {
    await _group(groupId);
    return _db.transaction(() async {
      final plan = await _loadPlan(groupId, planId);
      if (name == null && totalPaise == null) throw const PlanValidationFailure(_nothing);
      final cleanName = name == null ? null : _name(name);
      final total = totalPaise == null ? null : _validTotal(totalPaise);
      if (plan.archivedAt != null) throw const PlanConflictFailure(_archivedEdit);
      if (total != null) {
        final allocated = (await _allocationsOf(planId)).fold<int>(0, (s, a) => s + a.amountPaise);
        if (total < allocated) {
          throw PlanConflictFailure(
              'The plan total (INR ${_plain(total)}) cannot be less than what is already allocated '
              '(INR ${_plain(allocated)}). Lower the allocations first');
        }
      }
      await _touchPlan(
        plan,
        PlansCompanion(
          name: cleanName == null ? const Value<String>.absent() : Value<String>(cleanName),
          totalPaise: total == null ? const Value<int>.absent() : Value<int>(total),
        ),
      );
      return _respond(planId);
    });
  }

  @override
  Future<Plan> archive(String groupId, String planId) async {
    await _group(groupId);
    return _db.transaction(() async {
      final plan = await _loadPlan(groupId, planId);
      if (plan.archivedAt == null) {
        await _touchPlan(plan, PlansCompanion(archivedAt: Value<int?>(_db.nowMs())));
      }
      return _respond(planId);
    });
  }

  @override
  Future<Plan> restore(String groupId, String planId) async {
    await _group(groupId);
    return _db.transaction(() async {
      final plan = await _loadPlan(groupId, planId);
      if (plan.archivedAt != null) {
        if (await _activeByMonth(groupId, _monthOf(plan)) != null) {
          throw const PlanConflictFailure(_monthTaken);
        }
        await _touchPlan(plan, const PlansCompanion(archivedAt: Value<int?>(null)));
      }
      return _respond(planId);
    });
  }

  @override
  Future<void> delete(String groupId, String planId) async {
    await _group(groupId);
    await _db.transaction(() async {
      final plan = await _loadPlan(groupId, planId);
      // The backend checks every row that links to the plan, soft-deleted ones included.
      final has = await _db.customSelect(
          'SELECT 1 FROM transactions WHERE plan_id = ? LIMIT 1',
          variables: <Variable>[Variable<String>(planId)]).get();
      if (has.isNotEmpty) throw const PlanConflictFailure(_hasTransactions);
      for (final a in await _allocationsOf(planId)) {
        await _tombstoneAllocation(a);
      }
      final now = _db.nowMs();
      await (_db.update(_db.plans)..where((t) => t.id.equals(planId))).write(PlansCompanion(
        deletedAt: Value<int?>(now),
        updatedAt: Value<int>(now),
        version: Value<int>(plan.version + 1),
        dirty: const Value<bool>(true),
      ));
      await _db.logChange('plan', planId, 'delete');
    });
  }

  // ---- allocations ----------------------------------------------------------------------------------------------

  Allocation _toAllocation(AllocationRow a, CategoryScope scope) {
    final c = scope.byId[a.categoryId]!;
    return Allocation(
      id: a.id,
      planId: a.planId,
      categoryId: a.categoryId,
      parentCategoryId: c.parentId,
      categoryName: c.name,
      categoryIcon: c.icon,
      categoryColor: c.color,
      categoryArchived: c.archived,
      categoryHidden: scope.isHiddenDeep(c),
      amountPaise: a.amountPaise,
      alertThresholdPct: a.alertThresholdPct ?? defaultAlertThreshold,
    );
  }

  AllocationList _toList(PlanRow plan, List<AllocationRow> allocs, CategoryScope scope) =>
      AllocationList(
        planId: plan.id,
        totalPaise: plan.totalPaise,
        allocatedPaise: allocs.fold<int>(0, (s, a) => s + a.amountPaise),
        allocations: <Allocation>[for (final a in allocs) _toAllocation(a, scope)],
      );

  Future<PlanRow> _writablePlan(String groupId, String planId) async {
    final plan = await _loadPlan(groupId, planId);
    if (plan.archivedAt != null) throw const PlanConflictFailure(_archivedPlan);
    return plan;
  }

  Future<void> _tombstoneAllocation(AllocationRow a) async {
    final now = _db.nowMs();
    await (_db.update(_db.budgetAllocations)..where((t) => t.id.equals(a.id))).write(
      BudgetAllocationsCompanion(
        deletedAt: Value<int?>(now),
        updatedAt: Value<int>(now),
        version: Value<int>(a.version + 1),
        dirty: const Value<bool>(true),
      ),
    );
    await _db.logChange('budget_allocation', a.id, 'delete');
  }

  @override
  Future<AllocationList> allocations(String groupId, String planId) async {
    await _group(groupId);
    final plan = await _loadPlan(groupId, planId);
    return _toList(plan, await _allocationsOf(planId), await CategoryScope.load(_db));
  }

  @override
  Future<AllocationList> replaceAllocations(
    String groupId,
    String planId,
    List<AllocationDraft> allocations, {
    int? totalPaise,
  }) async {
    await _group(groupId);
    return _db.transaction(() async {
      final plan = await _writablePlan(groupId, planId);
      final wanted = <String, _Desired>{};
      for (final d in allocations) {
        final desired = _Desired(_validAmount(d.amountPaise), _validThreshold(d.alertThresholdPct));
        if (wanted.containsKey(d.categoryId)) throw const PlanValidationFailure(_duplicate);
        wanted[d.categoryId] = desired;
      }
      final newTotal = totalPaise == null ? null : _validTotal(totalPaise);
      final scope = await CategoryScope.load(_db);
      await _apply(plan, scope, wanted, replaceAll: true, newTotal: newTotal);
      final fresh = await (_db.select(_db.plans)..where((p) => p.id.equals(planId))).getSingle();
      return _toList(fresh, await _allocationsOf(planId), scope);
    });
  }

  @override
  Future<Allocation> upsertAllocation(
    String groupId,
    String planId,
    String categoryId, {
    required int amountPaise,
    int? thresholdPct,
  }) async {
    await _group(groupId);
    return _db.transaction(() async {
      final plan = await _writablePlan(groupId, planId);
      final desired = _Desired(_validAmount(amountPaise), _validThreshold(thresholdPct));
      final scope = await CategoryScope.load(_db);
      await _apply(plan, scope, <String, _Desired>{categoryId: desired}, replaceAll: false);
      final saved = (await _allocationsOf(planId)).firstWhere((a) => a.categoryId == categoryId);
      return _toAllocation(saved, scope);
    });
  }

  @override
  Future<Allocation> setThreshold(
      String groupId, String planId, String categoryId, int thresholdPct) async {
    await _group(groupId);
    return _db.transaction(() async {
      await _writablePlan(groupId, planId);
      final t = _validThreshold(thresholdPct);
      final existing = (await _allocationsOf(planId))
          .where((a) => a.categoryId == categoryId)
          .firstOrNull;
      if (existing == null) throw const PlanNotFoundFailure(_allocationNotFound);
      await (_db.update(_db.budgetAllocations)..where((x) => x.id.equals(existing.id))).write(
        BudgetAllocationsCompanion(
          alertThresholdPct: Value<int?>(t),
          updatedAt: Value<int>(_db.nowMs()),
          version: Value<int>(existing.version + 1),
          dirty: const Value<bool>(true),
        ),
      );
      await _db.logChange('budget_allocation', existing.id, 'update');
      final fresh = (await _allocationsOf(planId)).firstWhere((a) => a.categoryId == categoryId);
      return _toAllocation(fresh, await CategoryScope.load(_db));
    });
  }

  @override
  Future<void> deleteAllocation(String groupId, String planId, String categoryId) async {
    await _group(groupId);
    await _db.transaction(() async {
      await _writablePlan(groupId, planId);
      final existing = (await _allocationsOf(planId))
          .where((a) => a.categoryId == categoryId)
          .firstOrNull;
      if (existing == null) throw const PlanNotFoundFailure(_allocationNotFound);
      await _tombstoneAllocation(existing);
    });
  }

  /// The one place that validates and writes allocations (`AllocationServiceImpl.apply`). Must run inside a
  /// transaction: any failure rolls everything back.
  Future<void> _apply(
    PlanRow plan,
    CategoryScope scope,
    Map<String, _Desired> wanted, {
    required bool replaceAll,
    int? newTotal,
  }) async {
    final existing = <String, AllocationRow>{
      for (final a in await _allocationsOf(plan.id)) a.categoryId: a,
    };
    for (final id in wanted.keys) {
      final c = scope.find(id);
      if (c == null) throw const PlanNotFoundFailure(_categoryNotFound);
      if (!c.isExpense) throw const PlanValidationFailure(_expenseOnly);
      if (!existing.containsKey(id)) {
        if (c.archived) throw const PlanConflictFailure(_categoryArchived);
        if (scope.isHiddenDeep(c)) throw const PlanConflictFailure(_categoryHidden);
      }
    }
    final finalAmounts = <String, int>{};
    if (!replaceAll) {
      for (final a in existing.values) {
        finalAmounts[a.categoryId] = a.amountPaise;
      }
    }
    wanted.forEach((id, d) => finalAmounts[id] = d.amount);
    for (final id in finalAmounts.keys) {
      final c = scope.byId[id];
      final pid = c?.parentId;
      if (c != null && pid != null && finalAmounts.containsKey(pid)) {
        final parent = scope.byId[pid]!;
        throw PlanConflictFailure(
            "'${parent.name}' and its sub-category '${c.name}' cannot both have an allocation in the same "
            'plan. Keep only one of them');
      }
    }
    final total = newTotal ?? plan.totalPaise;
    final sum = finalAmounts.values.fold<int>(0, (s, v) => s + v);
    if (sum > total) {
      throw PlanConflictFailure(
          'The allocations (INR ${_plain(sum)}) would be more than the plan total (INR ${_plain(total)}). '
          'Raise the total or lower an allocation');
    }

    if (newTotal != null && newTotal != plan.totalPaise) {
      await _touchPlan(plan, PlansCompanion(totalPaise: Value<int>(newTotal)));
    }
    if (replaceAll) {
      for (final e in existing.entries) {
        if (!wanted.containsKey(e.key)) await _tombstoneAllocation(e.value);
      }
    }
    final now = _db.nowMs();
    for (final e in wanted.entries) {
      final a = existing[e.key];
      if (a == null) {
        final id = _db.newId();
        await _db.into(_db.budgetAllocations).insert(BudgetAllocationsCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              planId: plan.id,
              categoryId: e.key,
              amountPaise: e.value.amount,
              alertThresholdPct: Value<int?>(e.value.threshold),
              periodStart: plan.startDate,
              periodEnd: plan.endDate,
            ));
        await _db.logChange('budget_allocation', id, 'insert');
      } else if (a.amountPaise != e.value.amount || a.alertThresholdPct != e.value.threshold) {
        await (_db.update(_db.budgetAllocations)..where((t) => t.id.equals(a.id))).write(
          BudgetAllocationsCompanion(
            amountPaise: Value<int>(e.value.amount),
            alertThresholdPct: Value<int?>(e.value.threshold),
            updatedAt: Value<int>(now),
            version: Value<int>(a.version + 1),
            dirty: const Value<bool>(true),
          ),
        );
        await _db.logChange('budget_allocation', a.id, 'update');
      }
    }
  }

  // ---- summary --------------------------------------------------------------------------------------------------

  @override
  Future<PlanSummary> summary(String groupId, String planId) async {
    await _group(groupId);
    final plan = await _loadPlan(groupId, planId);
    return _build(groupId, plan);
  }

  @override
  Future<PlanSummary> current(String groupId, {PlanMonth? month}) async {
    await _group(groupId);
    final m = month != null
        ? _validMonth(month)
        : PlanMonth.fromDate(_db.clock());
    final s = await summaryOfMonth(groupId, m);
    if (s == null) throw const PlanNotFoundFailure(_noPlan);
    return s;
  }

  /// The summary of the ACTIVE plan of [month], or null (also used by the dashboard).
  Future<PlanSummary?> summaryOfMonth(String groupId, PlanMonth month) async {
    final plan = await _activeByMonth(groupId, month);
    return plan == null ? null : _build(groupId, plan);
  }

  Future<PlanSummary> _build(String groupId, PlanRow plan) async {
    final allocs = await _allocationsOf(plan.id);
    final scope = await CategoryScope.load(_db);
    final byCategory = <String, int>{};
    final byParent = <String, int>{};
    var totalSpent = 0;
    for (final r in await localSpendByCategory(_db, groupId, plan.startDate, plan.endDate)) {
      totalSpent += r.spentPaise;
      final cid = r.categoryId;
      if (cid == null) continue;
      byCategory[cid] = (byCategory[cid] ?? 0) + r.spentPaise;
      final pid = scope.find(cid)?.parentId;
      if (pid != null) byParent[pid] = (byParent[pid] ?? 0) + r.spentPaise;
    }
    var allocated = 0;
    var covered = 0;
    final rows = <CategorySpend>[];
    for (final a in allocs) {
      final c = scope.byId[a.categoryId]!;
      var spent = byCategory[c.id] ?? 0;
      if (c.parentId == null) spent += byParent[c.id] ?? 0;
      final threshold = a.alertThresholdPct ?? defaultAlertThreshold;
      allocated += a.amountPaise;
      covered += spent;
      rows.add(CategorySpend(
        allocationId: a.id,
        categoryId: c.id,
        parentCategoryId: c.parentId,
        categoryName: c.name,
        categoryIcon: c.icon,
        categoryColor: c.color,
        allocatedPaise: a.amountPaise,
        spentPaise: spent,
        remainingPaise: a.amountPaise - spent,
        percentUsed: localPercent(spent, a.amountPaise),
        alertThresholdPct: threshold,
        status: localStatus(spent, a.amountPaise, threshold),
      ));
    }
    final total = plan.totalPaise;
    return PlanSummary(
      plan: _toPlan(plan, allocs),
      totalPaise: total,
      allocatedPaise: allocated,
      unallocatedPaise: total - allocated,
      spentPaise: totalSpent,
      remainingPaise: total - totalSpent,
      percentUsed: localPercent(totalSpent, total),
      status: localStatus(totalSpent, total, defaultAlertThreshold),
      spentOutsideAllocationsPaise: totalSpent - covered,
      categories: rows,
    );
  }
}

/// Parses a `YYYY-MM` string for callers that hold text (kept for parity with the backend validator).
PlanMonth localParseMonth(String raw) {
  final m = PlanMonth.tryParse(raw.trim());
  if (m == null) throw const PlanValidationFailure(_monthFormat);
  if (!m.isSupported) {
    throw const PlanValidationFailure(
        'year and month must be between $minPlanYear-01 and $maxPlanYear-12');
  }
  return m;
}
