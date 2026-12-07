import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';

int _paise(Map<String, dynamic> json, String key) {
  final v = paiseFromWire(json[key]);
  if (v == null) throw const ApiFormatException();
  return v;
}

/// `totals` of the dashboard: the month income, expense and net (`income - expense`, negative when overspent).
/// Money is integer paise.
class DashboardTotals {
  const DashboardTotals({
    required this.incomePaise,
    required this.expensePaise,
    required this.netPaise,
  });

  factory DashboardTotals.fromJson(Map<String, dynamic> json) =>
      DashboardTotals(
        incomePaise: _paise(json, 'income'),
        expensePaise: _paise(json, 'expense'),
        netPaise: _paise(json, 'net'),
      );

  static const DashboardTotals zero =
      DashboardTotals(incomePaise: 0, expensePaise: 0, netPaise: 0);

  final int incomePaise;
  final int expensePaise;
  final int netPaise;
}

/// `budget`: the active plan of the month, as the Plans summary computes it. Null on the dashboard when the month has
/// no active plan. [percentUsed] is null when the plan total is 0.
class DashboardBudget {
  const DashboardBudget({
    required this.planId,
    required this.planName,
    required this.totalPaise,
    required this.spentPaise,
    required this.remainingPaise,
    required this.status,
    this.percentUsed,
  });

  factory DashboardBudget.fromJson(Map<String, dynamic> json) =>
      DashboardBudget(
        planId: json['planId'] as String,
        planName: json['planName'] as String? ?? '',
        totalPaise: _paise(json, 'totalAmount'),
        spentPaise: _paise(json, 'spentAmount'),
        remainingPaise: _paise(json, 'remainingAmount'),
        percentUsed: (json['percentUsed'] as num?)?.toDouble(),
        status: BudgetStatus.parse(json['status']),
      );

  final String planId;
  final String planName;
  final int totalPaise;
  final int spentPaise;

  /// `total - spent`; negative when over.
  final int remainingPaise;
  final double? percentUsed;
  final BudgetStatus status;

  bool get isOver => remainingPaise < 0 || status == BudgetStatus.over;

  /// Whole percent for display (the two-decimal server percent, rounded), 0 when the total is 0.
  int get percentLabel => percentUsed == null ? 0 : percentUsed!.round();

  /// Bar fill 0..1 (display only).
  double get fraction =>
      totalPaise <= 0 ? 0 : (spentPaise / totalPaise).clamp(0, 1).toDouble();
}

/// One top-level category of `topCategories` or `alerts`. The budget fields ([allocatedPaise], [percentUsed],
/// [alertThresholdPct], [status]) are null for a top category without an allocation; they are always set on an alert.
class DashboardCategory {
  const DashboardCategory({
    required this.categoryId,
    required this.categoryName,
    required this.spentPaise,
    this.categoryIcon,
    this.categoryColor,
    this.allocatedPaise,
    this.percentUsed,
    this.alertThresholdPct,
    this.status,
  });

  factory DashboardCategory.fromJson(Map<String, dynamic> json) {
    final status = json['status'];
    return DashboardCategory(
      categoryId: json['categoryId'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? 'Uncategorised',
      categoryIcon: json['categoryIcon'] as String?,
      categoryColor: json['categoryColor'] as String?,
      spentPaise: _paise(json, 'spentAmount'),
      allocatedPaise: paiseFromWire(json['allocatedAmount']),
      percentUsed: (json['percentUsed'] as num?)?.toDouble(),
      alertThresholdPct: (json['alertThresholdPct'] as num?)?.toInt(),
      status: status == null ? null : BudgetStatus.parse(status),
    );
  }

  final String categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final int spentPaise;
  final int? allocatedPaise;
  final double? percentUsed;
  final int? alertThresholdPct;
  final BudgetStatus? status;

  /// Whether the category has an allocation in the plan (so a bar and a status make sense).
  bool get isBudgeted => status != null && allocatedPaise != null;

  int get percentLabel => percentUsed == null ? 0 : percentUsed!.round();

  /// Bar fill 0..1 (display only).
  double get fraction => (allocatedPaise == null || allocatedPaise! <= 0)
      ? 0
      : (spentPaise / allocatedPaise!).clamp(0, 1).toDouble();

  /// Over the allocation by this many paise (0 when not over).
  int get overByPaise =>
      (allocatedPaise != null && spentPaise > allocatedPaise!)
          ? spentPaise - allocatedPaise!
          : 0;
}

/// `GET /groups/{gid}/dashboard?month=YYYY-MM` (docs/home/HOME_API.md): everything Home shows, in one read.
class Dashboard {
  const Dashboard({
    required this.month,
    required this.totals,
    required this.budget,
    required this.topCategories,
    required this.recent,
    required this.alerts,
  });

  factory Dashboard.fromJson(Map<String, dynamic> json) {
    final month = PlanMonth.tryParse(json['month'] as String?);
    final totals = json['totals'];
    final top = json['topCategories'];
    final recent = json['recent'];
    final alerts = json['alerts'];
    final budget = json['budget'];
    if (month == null ||
        totals is! Map<String, dynamic> ||
        top is! List ||
        recent is! List ||
        alerts is! List) {
      throw const ApiFormatException();
    }
    return Dashboard(
      month: month,
      totals: DashboardTotals.fromJson(totals),
      budget: budget is Map<String, dynamic>
          ? DashboardBudget.fromJson(budget)
          : null,
      topCategories: <DashboardCategory>[
        for (final c in top)
          DashboardCategory.fromJson(c as Map<String, dynamic>),
      ],
      recent: <Transaction>[
        for (final t in recent) Transaction.fromJson(t as Map<String, dynamic>),
      ],
      alerts: <DashboardCategory>[
        for (final a in alerts)
          DashboardCategory.fromJson(a as Map<String, dynamic>),
      ],
    );
  }

  final PlanMonth month;
  final DashboardTotals totals;

  /// Null when the month has no active plan (then [alerts] is empty).
  final DashboardBudget? budget;
  final List<DashboardCategory> topCategories;

  /// The latest 5 transactions of the group, whatever the month.
  final List<Transaction> recent;
  final List<DashboardCategory> alerts;
}

/// Key of one dashboard read: a group and a month.
class DashboardKey {
  const DashboardKey(this.groupId, this.month);

  final String groupId;
  final PlanMonth month;

  @override
  bool operator ==(Object other) =>
      other is DashboardKey && other.groupId == groupId && other.month == month;

  @override
  int get hashCode => Object.hash(groupId, month);
}
