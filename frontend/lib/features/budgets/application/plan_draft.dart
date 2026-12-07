import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';

/// One allocation line of the plan being edited in the wizard (local state until Review saves everything with one
/// bulk call). Money is integer paise.
class DraftAllocation {
  const DraftAllocation({
    required this.categoryId,
    required this.name,
    required this.amountPaise,
    this.parentCategoryId,
    this.icon,
    this.color,
    this.threshold = defaultAlertThreshold,
    this.spentPaise = 0,
  });

  factory DraftAllocation.fromCategory(
    Category c, {
    required int amountPaise,
    int threshold = defaultAlertThreshold,
  }) =>
      DraftAllocation(
        categoryId: c.id,
        parentCategoryId: c.parentId,
        name: c.name,
        icon: c.icon,
        color: c.color,
        amountPaise: amountPaise,
        threshold: threshold,
      );

  factory DraftAllocation.fromSpend(CategorySpend s) => DraftAllocation(
        categoryId: s.categoryId,
        parentCategoryId: s.parentCategoryId,
        name: s.categoryName,
        icon: s.categoryIcon,
        color: s.categoryColor,
        amountPaise: s.allocatedPaise,
        threshold: s.alertThresholdPct,
        spentPaise: s.spentPaise,
      );

  final String categoryId;
  final String? parentCategoryId;
  final String name;
  final String? icon;
  final String? color;
  final int amountPaise;
  final int threshold;

  /// Spent so far in the plan being edited (0 for a new plan); only shown on the Review bars.
  final int spentPaise;

  DraftAllocation copyWith({int? amountPaise, int? threshold}) =>
      DraftAllocation(
        categoryId: categoryId,
        parentCategoryId: parentCategoryId,
        name: name,
        icon: icon,
        color: color,
        amountPaise: amountPaise ?? this.amountPaise,
        threshold: threshold ?? this.threshold,
        spentPaise: spentPaise,
      );

  AllocationDraft toRequest() => AllocationDraft(
        categoryId: categoryId,
        amountPaise: amountPaise,
        // 80 is the server default: send it explicitly only when it is not the default, so a later change of the
        // default would not be baked into old plans.
        alertThresholdPct:
            threshold == defaultAlertThreshold ? null : threshold,
      );
}

/// The plan being created or edited. [planId] is null for a new plan until the save creates it.
class PlanDraft {
  PlanDraft.create({required this.month})
      : planId = null,
        originalName = null,
        name = '',
        totalPaise = 0,
        allocations = <DraftAllocation>[];

  PlanDraft.edit(PlanSummary s)
      : planId = s.plan.id,
        month = s.plan.month,
        originalName = s.plan.name,
        name = s.plan.name,
        totalPaise = s.totalPaise,
        allocations = <DraftAllocation>[
          for (final c in s.categories) DraftAllocation.fromSpend(c),
        ];

  /// Set when the plan exists on the server (an edit, or a create whose bulk save failed and is being retried).
  String? planId;

  /// Changeable only while the plan does not exist yet (create).
  PlanMonth month;

  /// Name of the existing plan (edit); null for a new one.
  final String? originalName;

  /// Typed name; blank means "the server default".
  String name;
  int totalPaise;
  final List<DraftAllocation> allocations;

  bool get isEdit => originalName != null;
  bool get exists => planId != null;

  int get allocatedPaise => allocations.fold(0, (a, e) => a + e.amountPaise);
  int get unallocatedPaise => totalPaise - allocatedPaise;
  bool get over => unallocatedPaise < 0;

  /// Name to send on create (null = server default).
  String? get nameForCreate {
    final t = name.trim();
    return t.isEmpty ? null : t;
  }

  /// Name to PATCH after an edit, or null when unchanged or blank.
  String? get nameChange {
    final t = name.trim();
    if (!isEdit || t.isEmpty || t == originalName) return null;
    return t;
  }

  int indexOf(String categoryId) =>
      allocations.indexWhere((a) => a.categoryId == categoryId);
}

/// Error text for the "Total budget" field, or null when valid: more than 0 and at most 10 crore, 2 decimals.
String? validatePlanTotalText(String? text) {
  final raw = (text ?? '').trim();
  if (raw.isEmpty) return 'Enter the total budget for the month';
  final cleaned = raw.replaceAll(RegExp(r'[\s,₹]'), '');
  if (cleaned.startsWith('-')) return 'The total must be greater than 0';
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(cleaned)) {
    return 'Enter a valid amount';
  }
  final dot = cleaned.indexOf('.');
  if (dot >= 0 && cleaned.length - dot - 1 > 2) {
    return 'Use at most 2 decimal places';
  }
  final paise = parsePaise(cleaned.endsWith('.')
      ? cleaned.substring(0, cleaned.length - 1)
      : cleaned);
  if (paise == null) return 'Enter a valid amount';
  if (paise <= 0) return 'The total must be greater than 0';
  if (paise > maxTotalPaise) {
    return 'The total can be at most ${formatPaise(maxTotalPaise)}';
  }
  return null;
}

/// Error text for an allocation amount, or null when valid: more than 0 and at most 1 crore, 2 decimals.
String? validateAllocationText(String? text) {
  final raw = (text ?? '').trim();
  if (raw.isEmpty) return 'Enter an amount';
  final cleaned = raw.replaceAll(RegExp(r'[\s,₹]'), '');
  if (cleaned.startsWith('-')) return 'Amount must be greater than 0';
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(cleaned)) {
    return 'Enter a valid amount';
  }
  final dot = cleaned.indexOf('.');
  if (dot >= 0 && cleaned.length - dot - 1 > 2) {
    return 'Use at most 2 decimal places';
  }
  final paise = parsePaise(cleaned.endsWith('.')
      ? cleaned.substring(0, cleaned.length - 1)
      : cleaned);
  if (paise == null) return 'Enter a valid amount';
  if (paise <= 0) return 'Amount must be greater than 0';
  if (paise > maxAllocationPaise) {
    return 'An allocation can be at most ${formatPaise(maxAllocationPaise)}';
  }
  return null;
}

/// The plan name is optional; when given it follows the server NameRules (1-100 characters, no control characters).
String? validatePlanName(String? text) {
  if ((text ?? '').trim().isEmpty) return null;
  return validateCategoryName(text)?.replaceAll('category name', 'plan name');
}

/// The server's parent / child rule, checked before the call so it rarely answers 409: a parent category and one of
/// its sub-categories can never both have an allocation in the same plan. Returns the same sentence as the server for
/// adding [candidate] to [current], or null when there is no overlap. Two different children of one parent are fine.
String? overlapMessage(Category candidate, List<DraftAllocation> current) {
  final parentId = candidate.parentId;
  if (parentId != null) {
    for (final a in current) {
      if (a.categoryId == parentId) {
        return "'${a.name}' and its sub-category '${candidate.name}' cannot both have an allocation in the same plan. Keep only one of them";
      }
    }
  }
  for (final a in current) {
    if (a.parentCategoryId == candidate.id) {
      return "'${candidate.name}' and its sub-category '${a.name}' cannot both have an allocation in the same plan. Keep only one of them";
    }
  }
  return null;
}

/// The server sentence for allocations above the total.
String overTotalMessage(int allocatedPaise, int totalPaise) =>
    'The allocations (${formatPaise(allocatedPaise)}) would be more than the plan total (${formatPaise(totalPaise)}). Raise the total or lower an allocation';
