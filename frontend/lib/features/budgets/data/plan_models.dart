import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_response.dart';

/// Alert thresholds an allocation may use (UX-THEME-10, PLANS_API): 75, 80 or 90; absent means the default 80.
const List<int> budgetAlertThresholds = <int>[75, 80, 90];
const int defaultAlertThreshold = 80;

/// Smallest and largest year the API accepts (400 otherwise): 2020-01 .. 2100-12.
const int minPlanYear = 2020;
const int maxPlanYear = 2100;

/// Largest single allocation (1 crore) and plan total (10 crore), in paise.
const int maxAllocationPaise = 10000000 * 100;
const int maxTotalPaise = maxPlanTotalPaise;

/// A calendar month, the key of a monthly plan. Value equality and ordering.
class PlanMonth implements Comparable<PlanMonth> {
  const PlanMonth(this.year, this.month)
      : assert(month >= 1 && month <= 12, 'month is 1..12');

  factory PlanMonth.fromDate(DateTime d) => PlanMonth(d.year, d.month);

  /// Parses `YYYY-MM` (the API's `period`); null when malformed.
  static PlanMonth? tryParse(String? period) {
    final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(period ?? '');
    if (m == null) return null;
    final year = int.parse(m.group(1)!);
    final month = int.parse(m.group(2)!);
    if (month < 1 || month > 12) return null;
    return PlanMonth(year, month);
  }

  final int year;
  final int month;

  static const List<String> _names = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// `YYYY-MM`, the format of `?month=` and of `period`.
  String get period => '$year-${month.toString().padLeft(2, '0')}';

  /// "November 2026".
  String get label => '${_names[month - 1]} $year';

  PlanMonth get previous =>
      month == 1 ? PlanMonth(year - 1, 12) : PlanMonth(year, month - 1);
  PlanMonth get next =>
      month == 12 ? PlanMonth(year + 1, 1) : PlanMonth(year, month + 1);

  /// The API only knows 2020-01 .. 2100-12.
  bool get isSupported => year >= minPlanYear && year <= maxPlanYear;
  bool get hasPrevious => previous.isSupported;
  bool get hasNext => next.isSupported;

  @override
  int compareTo(PlanMonth other) => year != other.year
      ? year.compareTo(other.year)
      : month.compareTo(other.month);

  @override
  bool operator ==(Object other) =>
      other is PlanMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => period;
}

/// How close spending is to an allocation or plan (server `status`).
enum BudgetStatus {
  ok('OK'),
  nearing('NEARING'),
  over('OVER');

  const BudgetStatus(this.apiValue);

  final String apiValue;

  static BudgetStatus parse(Object? raw) {
    final value = '$raw'.toUpperCase();
    for (final s in BudgetStatus.values) {
      if (s.apiValue == value) return s;
    }
    throw const ApiFormatException();
  }
}

/// The server rule, exact on paise (never on a rounded percent): OK while spent < threshold% of [allocatedPaise],
/// NEARING from the threshold up to and including 100%, OVER above 100%. A null threshold means the default 80. With
/// nothing allocated, any spending is OVER.
BudgetStatus budgetStatusFor({
  required int spentPaise,
  required int allocatedPaise,
  int? thresholdPct,
}) {
  if (allocatedPaise <= 0) {
    return spentPaise > 0 ? BudgetStatus.over : BudgetStatus.ok;
  }
  if (spentPaise > allocatedPaise) return BudgetStatus.over;
  final t = thresholdPct ?? defaultAlertThreshold;
  // spent / allocated >= t / 100  <=>  spent * 100 >= allocated * t
  if (spentPaise * 100 >= allocatedPaise * t) return BudgetStatus.nearing;
  return BudgetStatus.ok;
}

int _paise(Map<String, dynamic> json, String key) {
  final v = paiseFromWire(json[key]);
  if (v == null) throw const ApiFormatException();
  return v;
}

/// One monthly plan (`PlanResponse`). Money is integer paise.
class Plan {
  const Plan({
    required this.id,
    required this.groupId,
    required this.name,
    required this.month,
    required this.totalPaise,
    required this.allocatedPaise,
    required this.allocationCount,
    this.currency = 'INR',
    this.archived = false,
    this.copiedAllocations,
    this.skippedAllocations,
  });

  factory Plan.fromJson(Map<String, dynamic> json) {
    final month = PlanMonth.tryParse(json['period'] as String?) ??
        PlanMonth(json['year'] as int, json['month'] as int);
    return Plan(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      name: json['name'] as String,
      currency: json['currency'] as String? ?? 'INR',
      month: month,
      totalPaise: _paise(json, 'totalAmount'),
      allocatedPaise: _paise(json, 'allocatedAmount'),
      allocationCount: (json['allocationCount'] as num?)?.toInt() ?? 0,
      archived: json['archived'] as bool? ?? false,
      copiedAllocations: (json['copiedAllocations'] as num?)?.toInt(),
      skippedAllocations: (json['skippedAllocations'] as num?)?.toInt(),
    );
  }

  final String id;
  final String groupId;
  final String name;
  final String currency;
  final PlanMonth month;
  final int totalPaise;
  final int allocatedPaise;
  final int allocationCount;
  final bool archived;

  /// Only on the response of a create with `copyFromPrevious`.
  final int? copiedAllocations;
  final int? skippedAllocations;

  /// `totalAmount - allocatedAmount`, computed exactly.
  int get unallocatedPaise => totalPaise - allocatedPaise;
}

/// One allocation line (`AllocationResponse`): the envelope of one category in a plan. [categoryName],
/// [categoryIcon] and [categoryColor] are the values effective for the group.
class Allocation {
  const Allocation({
    required this.id,
    required this.planId,
    required this.categoryId,
    required this.categoryName,
    required this.amountPaise,
    this.parentCategoryId,
    this.categoryIcon,
    this.categoryColor,
    this.categoryArchived = false,
    this.categoryHidden = false,
    this.alertThresholdPct = defaultAlertThreshold,
  });

  factory Allocation.fromJson(Map<String, dynamic> json) => Allocation(
        id: json['id'] as String,
        planId: json['planId'] as String,
        categoryId: json['categoryId'] as String,
        parentCategoryId: json['parentCategoryId'] as String?,
        categoryName: json['categoryName'] as String,
        categoryIcon: json['categoryIcon'] as String?,
        categoryColor: json['categoryColor'] as String?,
        categoryArchived: json['categoryArchived'] as bool? ?? false,
        categoryHidden: json['categoryHidden'] as bool? ?? false,
        amountPaise: _paise(json, 'amount'),
        alertThresholdPct: (json['alertThresholdPct'] as num?)?.toInt() ??
            defaultAlertThreshold,
      );

  final String id;
  final String planId;
  final String categoryId;
  final String? parentCategoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final bool categoryArchived;
  final bool categoryHidden;
  final int amountPaise;

  /// Effective value (the server always shows 75, 80 or 90).
  final int alertThresholdPct;
}

/// `GET .../allocations` and the response of the bulk replace: the allocations with the envelope.
class AllocationList {
  const AllocationList({
    required this.planId,
    required this.totalPaise,
    required this.allocatedPaise,
    required this.allocations,
  });

  factory AllocationList.fromJson(Map<String, dynamic> json) {
    final list = json['allocations'];
    if (list is! List) throw const ApiFormatException();
    return AllocationList(
      planId: json['planId'] as String,
      totalPaise: _paise(json, 'totalAmount'),
      allocatedPaise: _paise(json, 'allocatedAmount'),
      allocations: <Allocation>[
        for (final a in list) Allocation.fromJson(a as Map<String, dynamic>),
      ],
    );
  }

  final String planId;
  final int totalPaise;
  final int allocatedPaise;
  final List<Allocation> allocations;

  int get unallocatedPaise => totalPaise - allocatedPaise;
}

/// One entry of the bulk replace body: `{categoryId, amount, alertThresholdPct?}`. A null threshold means the
/// default 80 on the server.
class AllocationDraft {
  const AllocationDraft({
    required this.categoryId,
    required this.amountPaise,
    this.alertThresholdPct,
  });

  final String categoryId;
  final int amountPaise;
  final int? alertThresholdPct;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'categoryId': categoryId,
        'amount': paiseToWire(amountPaise),
        if (alertThresholdPct != null) 'alertThresholdPct': alertThresholdPct,
      };
}

/// One category row of a summary (`SummaryCategoryResponse`). [percentUsed] is the server's two-decimal percent.
class CategorySpend {
  const CategorySpend({
    required this.allocationId,
    required this.categoryId,
    required this.categoryName,
    required this.allocatedPaise,
    required this.spentPaise,
    required this.remainingPaise,
    required this.status,
    this.parentCategoryId,
    this.categoryIcon,
    this.categoryColor,
    this.percentUsed,
    this.alertThresholdPct = defaultAlertThreshold,
  });

  factory CategorySpend.fromJson(Map<String, dynamic> json) => CategorySpend(
        allocationId: json['allocationId'] as String,
        categoryId: json['categoryId'] as String,
        parentCategoryId: json['parentCategoryId'] as String?,
        categoryName: json['categoryName'] as String,
        categoryIcon: json['categoryIcon'] as String?,
        categoryColor: json['categoryColor'] as String?,
        allocatedPaise: _paise(json, 'allocatedAmount'),
        spentPaise: _paise(json, 'spentAmount'),
        remainingPaise: _paise(json, 'remainingAmount'),
        percentUsed: (json['percentUsed'] as num?)?.toDouble(),
        alertThresholdPct: (json['alertThresholdPct'] as num?)?.toInt() ??
            defaultAlertThreshold,
        status: BudgetStatus.parse(json['status']),
      );

  final String allocationId;
  final String categoryId;
  final String? parentCategoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final int allocatedPaise;
  final int spentPaise;

  /// `allocated - spent`; negative when over.
  final int remainingPaise;
  final double? percentUsed;
  final int alertThresholdPct;
  final BudgetStatus status;

  /// spent / allocated for a progress bar (0 when nothing is allocated); above 1 means over. Display only.
  double get progress => allocatedPaise <= 0 ? 0 : spentPaise / allocatedPaise;
}

/// `GET .../summary` and `GET .../plans/current`: the plan, its envelope, spending and one row per allocation.
/// [percentUsed] is null when the plan total is 0.
class PlanSummary {
  const PlanSummary({
    required this.plan,
    required this.totalPaise,
    required this.allocatedPaise,
    required this.unallocatedPaise,
    required this.spentPaise,
    required this.remainingPaise,
    required this.status,
    required this.spentOutsideAllocationsPaise,
    required this.categories,
    this.percentUsed,
  });

  factory PlanSummary.fromJson(Map<String, dynamic> json) {
    final rows = json['categories'];
    final plan = json['plan'];
    if (rows is! List || plan is! Map<String, dynamic>) {
      throw const ApiFormatException();
    }
    return PlanSummary(
      plan: Plan.fromJson(plan),
      totalPaise: _paise(json, 'totalAmount'),
      allocatedPaise: _paise(json, 'allocatedAmount'),
      unallocatedPaise: _paise(json, 'unallocatedAmount'),
      spentPaise: _paise(json, 'spentAmount'),
      remainingPaise: _paise(json, 'remainingAmount'),
      percentUsed: (json['percentUsed'] as num?)?.toDouble(),
      status: BudgetStatus.parse(json['status']),
      spentOutsideAllocationsPaise:
          paiseFromWire(json['spentOutsideAllocations']) ?? 0,
      categories: <CategorySpend>[
        for (final c in rows) CategorySpend.fromJson(c as Map<String, dynamic>),
      ],
    );
  }

  final Plan plan;
  final int totalPaise;
  final int allocatedPaise;
  final int unallocatedPaise;
  final int spentPaise;
  final int remainingPaise;

  /// Null when the total is 0.
  final double? percentUsed;
  final BudgetStatus status;
  final int spentOutsideAllocationsPaise;
  final List<CategorySpend> categories;

  /// "N% allocated" of the header card: allocated / total, integer, half up (0 when the total is 0).
  int get allocatedPercent => percentOf(allocatedPaise, totalPaise);

  /// Spent as a whole percent of the total, or null when the total is 0.
  int? get spentPercent =>
      totalPaise <= 0 ? null : percentOf(spentPaise, totalPaise);
}

/// Value key of "the plan of [month] in [groupId]" for providers.
class PlanKey {
  const PlanKey(this.groupId, this.month);

  final String groupId;
  final PlanMonth month;

  @override
  bool operator ==(Object other) =>
      other is PlanKey && other.groupId == groupId && other.month == month;

  @override
  int get hashCode => Object.hash(groupId, month);
}

/// What a plans list call asks for (value equality, keys a Riverpod family).
class PlansQuery {
  const PlansQuery({
    required this.groupId,
    this.month,
    this.includeArchived = false,
  });

  final String groupId;
  final PlanMonth? month;
  final bool includeArchived;

  @override
  bool operator ==(Object other) =>
      other is PlansQuery &&
      other.groupId == groupId &&
      other.month == month &&
      other.includeArchived == includeArchived;

  @override
  int get hashCode => Object.hash(groupId, month, includeArchived);
}
