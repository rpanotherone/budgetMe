import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/categories/data/category_models.dart';

/// `2026-11-10` for the wire (date only, no time zone).
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Parses `YYYY-MM-DD` to a local date-only [DateTime]. Throws [ApiFormatException] on anything else.
DateTime parseIsoDate(Object? raw) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('$raw');
  if (m == null) throw const ApiFormatException();
  return DateTime(
      int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

int _paise(Object? v) {
  final p = paiseFromWire(v);
  if (p == null) throw const ApiFormatException();
  return p;
}

/// A transaction as the Transactions API returns it (docs/transactions/TRANSACTIONS_API.md). Money is integer
/// paise. [categoryName], [categoryIcon] and [categoryColor] are the group's effective values. The reserved fields
/// (`receiptUrl`, `recurring`, `recurrenceRule`) are not read: they are always empty in the MVP.
class Transaction {
  const Transaction({
    required this.id,
    required this.groupId,
    required this.type,
    required this.amountPaise,
    required this.date,
    required this.categoryId,
    required this.categoryName,
    required this.version,
    this.description,
    this.parentCategoryId,
    this.categoryIcon,
    this.categoryColor,
    this.createdById,
    this.createdByName,
    this.canModify = false,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final by = json['createdBy'];
    return Transaction(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      type: CategoryType.parse(json['type']),
      amountPaise: _paise(json['amount']),
      date: parseIsoDate(json['txnDate']),
      description: json['description'] as String?,
      categoryId: json['categoryId'] as String? ?? '',
      parentCategoryId: json['parentCategoryId'] as String?,
      categoryName: json['categoryName'] as String? ?? 'Uncategorised',
      categoryIcon: json['categoryIcon'] as String?,
      categoryColor: json['categoryColor'] as String?,
      createdById: by is Map ? by['id'] as String? : null,
      createdByName: by is Map ? by['name'] as String? : null,
      canModify: json['canModify'] as bool? ?? false,
      version: (json['version'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String groupId;
  final CategoryType type;
  final int amountPaise;
  final DateTime date;
  final String? description;
  final String categoryId;
  final String? parentCategoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final String? createdById;
  final String? createdByName;

  /// Whether PATCH / DELETE would be allowed for the caller (ADMIN any row, EDITOR own rows, VIEWER none).
  final bool canModify;

  /// Optimistic-concurrency token: send it back on PATCH.
  final int version;

  bool get isIncome => type == CategoryType.income;

  /// The row title: the description, else the category name.
  String get title {
    final d = description?.trim();
    return d == null || d.isEmpty ? categoryName : d;
  }

  /// Positive for income, negative for expense.
  int get signedPaise => isIncome ? amountPaise : -amountPaise;
}

/// Totals of a filtered set (`totals` in the list response, `net = income - expense`).
class TransactionTotals {
  const TransactionTotals({
    required this.expensePaise,
    required this.incomePaise,
    required this.netPaise,
    required this.count,
  });

  factory TransactionTotals.fromJson(Map<String, dynamic> json) =>
      TransactionTotals(
        expensePaise: _paise(json['expense']),
        incomePaise: _paise(json['income']),
        netPaise: _paise(json['net']),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );

  static const TransactionTotals zero =
      TransactionTotals(expensePaise: 0, incomePaise: 0, netPaise: 0, count: 0);

  final int expensePaise;
  final int incomePaise;
  final int netPaise;
  final int count;
}

/// The full totals of one day inside the filters (`dayTotals`).
class DayTotal {
  const DayTotal({
    required this.date,
    required this.expensePaise,
    required this.incomePaise,
    required this.netPaise,
  });

  factory DayTotal.fromJson(Map<String, dynamic> json) => DayTotal(
        date: parseIsoDate(json['date']),
        expensePaise: _paise(json['expense']),
        incomePaise: _paise(json['income']),
        netPaise: _paise(json['net']),
      );

  final DateTime date;
  final int expensePaise;
  final int incomePaise;
  final int netPaise;
}

/// One page of `GET /groups/{id}/transactions`.
class TransactionPage {
  const TransactionPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalCount,
    required this.totalPages,
    required this.hasNext,
    required this.totals,
    required this.dayTotals,
  });

  factory TransactionPage.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    final totals = json['totals'];
    final days = json['dayTotals'];
    if (items is! List || totals is! Map<String, dynamic>) {
      throw const ApiFormatException();
    }
    return TransactionPage(
      items: <Transaction>[
        for (final i in items) Transaction.fromJson(i as Map<String, dynamic>),
      ],
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? items.length,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? items.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      hasNext: json['hasNext'] as bool? ?? false,
      totals: TransactionTotals.fromJson(totals),
      dayTotals: days is List
          ? <DayTotal>[
              for (final d in days)
                DayTotal.fromJson(d as Map<String, dynamic>),
            ]
          : const <DayTotal>[],
    );
  }

  final List<Transaction> items;
  final int page;
  final int size;
  final int totalCount;
  final int totalPages;
  final bool hasNext;
  final TransactionTotals totals;
  final List<DayTotal> dayTotals;
}

/// One row of `GET .../transactions/summary` (one per type and stored category, not rolled up).
class CategoryTotal {
  const CategoryTotal({
    required this.type,
    required this.categoryId,
    required this.categoryName,
    required this.amountPaise,
    required this.count,
    this.parentCategoryId,
    this.categoryIcon,
    this.categoryColor,
  });

  factory CategoryTotal.fromJson(Map<String, dynamic> json) => CategoryTotal(
        type: CategoryType.parse(json['type']),
        categoryId: json['categoryId'] as String? ?? '',
        parentCategoryId: json['parentCategoryId'] as String?,
        categoryName: json['categoryName'] as String? ?? 'Uncategorised',
        categoryIcon: json['categoryIcon'] as String?,
        categoryColor: json['categoryColor'] as String?,
        amountPaise: _paise(json['amount']),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );

  final CategoryType type;
  final String categoryId;
  final String? parentCategoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final int amountPaise;
  final int count;
}

/// `GET .../transactions/summary?from=&to=` (for Home and Reports later).
class TransactionSummary {
  const TransactionSummary({
    required this.from,
    required this.to,
    required this.totals,
    required this.categories,
  });

  factory TransactionSummary.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'];
    final cats = json['categories'];
    if (totals is! Map<String, dynamic>) throw const ApiFormatException();
    return TransactionSummary(
      from: parseIsoDate(json['from']),
      to: parseIsoDate(json['to']),
      totals: TransactionTotals.fromJson(totals),
      categories: cats is List
          ? <CategoryTotal>[
              for (final c in cats)
                CategoryTotal.fromJson(c as Map<String, dynamic>),
            ]
          : const <CategoryTotal>[],
    );
  }

  final DateTime from;
  final DateTime to;
  final TransactionTotals totals;
  final List<CategoryTotal> categories;
}

const Object _keep = Object();

/// The filters of the Activity list. Value equality so it can key a Riverpod family. [query] is the trimmed text
/// search (blank = none).
class TransactionFilters {
  const TransactionFilters({
    this.type,
    this.categoryId,
    this.categoryName,
    this.from,
    this.to,
    this.query = '',
  });

  /// Null = all.
  final CategoryType? type;
  final String? categoryId;

  /// Display only (not part of the request or of equality): the name shown in the filter sheet.
  final String? categoryName;
  final DateTime? from;
  final DateTime? to;
  final String query;

  static const TransactionFilters none = TransactionFilters();

  /// Filters other than the type chips and the search box (the "Filters" button badge).
  int get extraCount =>
      (categoryId != null ? 1 : 0) + (from != null || to != null ? 1 : 0);

  bool get isActive =>
      type != null ||
      categoryId != null ||
      from != null ||
      to != null ||
      query.isNotEmpty;

  TransactionFilters copyWith({
    Object? type = _keep,
    Object? categoryId = _keep,
    Object? categoryName = _keep,
    Object? from = _keep,
    Object? to = _keep,
    String? query,
  }) =>
      TransactionFilters(
        type: identical(type, _keep) ? this.type : type as CategoryType?,
        categoryId: identical(categoryId, _keep)
            ? this.categoryId
            : categoryId as String?,
        categoryName: identical(categoryName, _keep)
            ? this.categoryName
            : categoryName as String?,
        from: identical(from, _keep) ? this.from : from as DateTime?,
        to: identical(to, _keep) ? this.to : to as DateTime?,
        query: query ?? this.query,
      );

  @override
  bool operator ==(Object other) =>
      other is TransactionFilters &&
      other.type == type &&
      other.categoryId == categoryId &&
      other.from == from &&
      other.to == to &&
      other.query == query;

  @override
  int get hashCode => Object.hash(type, categoryId, from, to, query);
}

/// Key of one Activity list: a group and its filters.
class TransactionsQuery {
  const TransactionsQuery(this.groupId, this.filters);

  final String groupId;
  final TransactionFilters filters;

  @override
  bool operator ==(Object other) =>
      other is TransactionsQuery &&
      other.groupId == groupId &&
      other.filters == filters;

  @override
  int get hashCode => Object.hash(groupId, filters);
}
