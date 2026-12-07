import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

class _Row {
  _Row({
    required this.id,
    required this.groupId,
    required this.type,
    required this.amountPaise,
    required this.date,
    required this.categoryId,
    required this.createdById,
    required this.createdByName,
    this.description,
  });

  final String id;
  final String groupId;
  final CategoryType type;
  int amountPaise;
  DateTime date;
  String categoryId;
  String? description;
  final String createdById;
  final String createdByName;
  int version = 0;
  bool deleted = false;
}

/// In-memory [TransactionsRepository] that follows docs/transactions/TRANSACTIONS_API.md: roles (ADMIN any row,
/// EDITOR own rows, VIEWER reads), category rules (type, archived, hidden), validation, sort
/// `date desc, id desc`, filters with parent roll-up, paging, whole-set totals, day totals, soft delete and the
/// optimistic `version`. Categories are resolved through [categories] so a test shares one
/// `MockCategoriesRepository` with the Categories screens. Test double only; the app never uses it.
class MockTransactionsRepository implements TransactionsRepository {
  MockTransactionsRepository({
    required this.categories,
    Map<String, GroupRole>? roles,
    this.me = mockMe,
    this.meName = 'Ada',
    this.failure,
    this.failNext,
  }) : roles = roles ?? mockTxnRoles();

  final CategoriesRepository categories;

  /// My role per group id; a group that is not here is `Group not found`.
  final Map<String, GroupRole> roles;
  final String me;
  final String meName;

  /// When set, every call throws it.
  TransactionFailure? failure;

  /// When set, the NEXT call throws it and the field is cleared.
  TransactionFailure? failNext;

  /// Calls received, e.g. `create:g-personal`; for assertions.
  final List<String> calls = <String>[];

  /// Query parameters of the last `list` call, for assertions.
  TransactionFilters? lastFilters;
  int? lastPage;

  final List<_Row> _rows = <_Row>[];
  int _seq = 0;

  /// Rows of other users (to test EDITOR ownership): created through [seed] with another creator.
  Transaction seed(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
    String? createdById,
    String createdByName = 'Ben',
  }) {
    final row = _Row(
      id: 'txn-${(++_seq).toString().padLeft(4, '0')}',
      groupId: groupId,
      type: type,
      amountPaise: amountPaise,
      date: DateTime(date.year, date.month, date.day),
      categoryId: categoryId,
      description: description,
      createdById: createdById ?? me,
      createdByName: createdById == null ? meName : createdByName,
    );
    _rows.add(row);
    return _view(row, _role(groupId), const <Category>[]);
  }

  /// Bumps the stored version as if another user had edited the row (to test the 409).
  void touch(String id) {
    final r = _rows.firstWhere((x) => x.id == id);
    r.version++;
  }

  /// Removes a row without going through the API (another user deleted it).
  void removeSilently(String id) =>
      _rows.firstWhere((x) => x.id == id).deleted = true;

  void _enter(String call) {
    calls.add(call);
    final f = failure ?? failNext;
    failNext = null;
    if (f != null) throw f;
  }

  GroupRole _role(String groupId) {
    final r = roles[groupId];
    if (r == null) throw const TransactionNotFoundFailure('Group not found');
    return r;
  }

  GroupRole _writer(String groupId) {
    final r = _role(groupId);
    if (!r.canWrite) {
      throw const TransactionForbiddenFailure(
          'You do not have permission to do this in this group');
    }
    return r;
  }

  Future<List<Category>> _scope(String groupId) async {
    final list = await categories.list(groupId,
        includeHidden: true, includeArchived: true);
    return <Category>[
      for (final c in list.categories) ...<Category>[c, ...c.children],
    ];
  }

  bool _canModify(_Row r, GroupRole role) =>
      role.isAdmin || (role == GroupRole.editor && r.createdById == me);

  Transaction _view(_Row r, GroupRole role, List<Category> scope) {
    Category? c;
    for (final x in scope) {
      if (x.id == r.categoryId) c = x;
    }
    return Transaction(
      id: r.id,
      groupId: r.groupId,
      type: r.type,
      amountPaise: r.amountPaise,
      date: r.date,
      description: r.description,
      categoryId: r.categoryId,
      parentCategoryId: c?.parentId,
      categoryName: c?.name ?? 'Uncategorised',
      categoryIcon: c?.icon,
      categoryColor: c?.color,
      createdById: r.createdById,
      createdByName: r.createdByName,
      canModify: _canModify(r, role),
      version: r.version,
    );
  }

  Category _checkCategory(
      List<Category> scope, String categoryId, CategoryType type) {
    Category? c;
    for (final x in scope) {
      if (x.id == categoryId) c = x;
    }
    if (c == null) throw const TransactionNotFoundFailure('Category not found');
    if (c.type != type) {
      throw TransactionValidationFailure(type == CategoryType.expense
          ? 'An expense needs an EXPENSE category'
          : 'An income needs an INCOME category');
    }
    Category? parent;
    for (final x in scope) {
      if (x.id == c.parentId) parent = x;
    }
    if (c.archived) {
      throw const TransactionConflictFailure('That category is archived');
    }
    if (c.hidden || (parent?.hidden ?? false)) {
      throw const TransactionConflictFailure('That category is hidden');
    }
    return c;
  }

  static int _validAmount(int paise) {
    if (paise <= 0) {
      throw const TransactionValidationFailure('amount must be more than 0');
    }
    if (paise > 100000000 * 100) {
      throw const TransactionValidationFailure('amount is too large');
    }
    return paise;
  }

  void _checkDate(DateTime d, DateTime today) {
    if (d.isBefore(DateTime(2000)) ||
        d.isAfter(DateTime(today.year + 1, today.month, today.day))) {
      throw const TransactionValidationFailure(
          'txnDate must be between 2000-01-01 and one year from today');
    }
  }

  String? _cleanDescription(String? d) {
    final t = d?.trim();
    if (t == null || t.isEmpty) return null;
    if (t.runes.length > 500) {
      throw const TransactionValidationFailure(
          'description must be at most 500 characters');
    }
    return t;
  }

  /// The date the mock treats as today (for the date-range rule).
  DateTime today = DateTime(2100);

  @override
  Future<TransactionPage> list(
    String groupId,
    TransactionFilters filters, {
    int page = 0,
    int size = transactionsPageSize,
  }) async {
    _enter('list:$groupId:$page');
    lastFilters = filters;
    lastPage = page;
    final role = _role(groupId);
    final scope = await _scope(groupId);
    Set<String>? catIds;
    if (filters.categoryId != null) {
      Category? c;
      for (final x in scope) {
        if (x.id == filters.categoryId) c = x;
      }
      if (c == null) {
        throw const TransactionNotFoundFailure('Category not found');
      }
      catIds = <String>{
        c.id,
        for (final x in scope)
          if (x.parentId == c.id) x.id,
      };
    }
    final q = filters.query.trim().toLowerCase();
    final all = <_Row>[
      for (final r in _rows)
        if (!r.deleted &&
            r.groupId == groupId &&
            (filters.type == null || r.type == filters.type) &&
            (catIds == null || catIds.contains(r.categoryId)) &&
            (filters.from == null || !r.date.isBefore(filters.from!)) &&
            (filters.to == null || !r.date.isAfter(filters.to!)) &&
            (q.isEmpty || (r.description ?? '').toLowerCase().contains(q)))
          r,
    ]..sort((a, b) {
        final d = b.date.compareTo(a.date);
        return d != 0 ? d : b.id.compareTo(a.id);
      });
    var expense = 0;
    var income = 0;
    for (final r in all) {
      if (r.type == CategoryType.income) {
        income += r.amountPaise;
      } else {
        expense += r.amountPaise;
      }
    }
    final start = page * size;
    final slice = start >= all.length
        ? const <_Row>[]
        : all.sublist(start, (start + size).clamp(0, all.length));
    final days = <DateTime>{for (final r in slice) r.date};
    final dayTotals = <DayTotal>[
      for (final d in days.toList()..sort((a, b) => b.compareTo(a)))
        _day(d, all.where((r) => r.date == d)),
    ];
    return TransactionPage(
      items: <Transaction>[for (final r in slice) _view(r, role, scope)],
      page: page,
      size: size,
      totalCount: all.length,
      totalPages: (all.length / size).ceil(),
      hasNext: start + size < all.length,
      totals: TransactionTotals(
          expensePaise: expense,
          incomePaise: income,
          netPaise: income - expense,
          count: all.length),
      dayTotals: dayTotals,
    );
  }

  DayTotal _day(DateTime d, Iterable<_Row> rows) {
    var e = 0;
    var i = 0;
    for (final r in rows) {
      if (r.type == CategoryType.income) {
        i += r.amountPaise;
      } else {
        e += r.amountPaise;
      }
    }
    return DayTotal(date: d, expensePaise: e, incomePaise: i, netPaise: i - e);
  }

  @override
  Future<Transaction> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
  }) async {
    _enter('create:$groupId');
    final role = _writer(groupId);
    final amount = _validAmount(amountPaise);
    _checkDate(date, today);
    final desc = _cleanDescription(description);
    final scope = await _scope(groupId);
    _checkCategory(scope, categoryId, type);
    final row = _Row(
      id: 'txn-${(++_seq).toString().padLeft(4, '0')}',
      groupId: groupId,
      type: type,
      amountPaise: amount,
      date: DateTime(date.year, date.month, date.day),
      categoryId: categoryId,
      description: desc,
      createdById: me,
      createdByName: meName,
    );
    _rows.add(row);
    return _view(row, role, scope);
  }

  _Row _find(String groupId, String id) {
    for (final r in _rows) {
      if (r.id == id && r.groupId == groupId && !r.deleted) return r;
    }
    throw const TransactionNotFoundFailure('Transaction not found');
  }

  @override
  Future<Transaction> get(String groupId, String id) async {
    _enter('get:$groupId:$id');
    final role = _role(groupId);
    final r = _find(groupId, id);
    return _view(r, role, await _scope(groupId));
  }

  @override
  Future<Transaction> update(
    String groupId,
    String id, {
    required int version,
    int? amountPaise,
    String? categoryId,
    DateTime? date,
    String? description,
  }) async {
    _enter('update:$groupId:$id:$version');
    final role = _writer(groupId);
    final r = _find(groupId, id);
    if (!_canModify(r, role)) {
      throw const TransactionForbiddenFailure(
          'You can only change your own transactions');
    }
    if (amountPaise == null &&
        categoryId == null &&
        date == null &&
        description == null) {
      throw const TransactionValidationFailure('Provide a field to update');
    }
    final scope = await _scope(groupId);
    final amount = amountPaise == null ? null : _validAmount(amountPaise);
    if (date != null) _checkDate(date, today);
    final desc = description == null ? null : _cleanDescription(description);
    if (categoryId != null && categoryId != r.categoryId) {
      _checkCategory(scope, categoryId, r.type);
    }
    if (version != r.version) {
      throw const TransactionConflictFailure(
          'This transaction was changed by someone else. Reload it and try again');
    }
    if (amount != null) r.amountPaise = amount;
    if (categoryId != null) r.categoryId = categoryId;
    if (date != null) r.date = DateTime(date.year, date.month, date.day);
    if (description != null) r.description = desc;
    r.version++;
    return _view(r, role, scope);
  }

  @override
  Future<void> delete(String groupId, String id) async {
    _enter('delete:$groupId:$id');
    final role = _writer(groupId);
    final r = _find(groupId, id);
    if (!_canModify(r, role)) {
      throw const TransactionForbiddenFailure(
          'You can only change your own transactions');
    }
    r.deleted = true;
  }

  @override
  Future<TransactionSummary> summary(
      String groupId, DateTime from, DateTime to) async {
    _enter('summary:$groupId');
    _role(groupId);
    final rows = <_Row>[
      for (final r in _rows)
        if (!r.deleted &&
            r.groupId == groupId &&
            !r.date.isBefore(from) &&
            !r.date.isAfter(to))
          r,
    ];
    final scope = await _scope(groupId);
    var e = 0;
    var i = 0;
    final byCat = <String, (CategoryType, int, int)>{};
    for (final r in rows) {
      if (r.type == CategoryType.income) {
        i += r.amountPaise;
      } else {
        e += r.amountPaise;
      }
      final k = byCat[r.categoryId] ?? (r.type, 0, 0);
      byCat[r.categoryId] = (r.type, k.$2 + r.amountPaise, k.$3 + 1);
    }
    final cats = <CategoryTotal>[
      for (final en in byCat.entries)
        () {
          Category? c;
          for (final x in scope) {
            if (x.id == en.key) c = x;
          }
          return CategoryTotal(
            type: en.value.$1,
            categoryId: en.key,
            parentCategoryId: c?.parentId,
            categoryName: c?.name ?? 'Uncategorised',
            categoryIcon: c?.icon,
            categoryColor: c?.color,
            amountPaise: en.value.$2,
            count: en.value.$3,
          );
        }(),
    ]..sort((a, b) {
        if (a.type != b.type) return a.type == CategoryType.expense ? -1 : 1;
        return b.amountPaise.compareTo(a.amountPaise);
      });
    return TransactionSummary(
      from: from,
      to: to,
      totals: TransactionTotals(
          expensePaise: e, incomePaise: i, netPaise: i - e, count: rows.length),
      categories: cats,
    );
  }
}

/// Roles of the signed-in test user per group, the same as `mockGroups()`: ADMIN in g-personal and g-family, EDITOR
/// in g-business, VIEWER in g-flat.
Map<String, GroupRole> mockTxnRoles() => <String, GroupRole>{
      'g-personal': GroupRole.admin,
      'g-family': GroupRole.admin,
      'g-business': GroupRole.editor,
      'g-flat': GroupRole.viewer,
    };
