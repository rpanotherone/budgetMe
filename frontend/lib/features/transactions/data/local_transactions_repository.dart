import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:drift/drift.dart';

const String _notFound = 'Transaction not found';
const String _categoryNotFound = 'Category not found';
const String _categoryArchived = 'This category is archived and cannot be used for a transaction';
const String _categoryHidden = 'This category is hidden and cannot be used for a transaction';
const String _nothing = 'Provide a field to update';
const String _stale = 'This transaction was changed by someone else. Reload it and try again';
const String _uncategorised = 'Uncategorised';

/// 10 crore in paise.
const int maxTransactionPaise = 100000000 * 100;
const int maxDescriptionLength = 500;
const int maxSearchLength = 100;
final DateTime _minDate = DateTime(2000, 1, 1);

String _plain(int paise) =>
    '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

/// The WHERE clause shared by list, totals, day totals and summary (`TransactionQueries`).
class LocalTxnFilter {
  LocalTxnFilter(this.groupId,
      {this.type, this.categoryIds, this.from, this.to, this.like});

  final String groupId;
  final String? type;
  final List<String>? categoryIds;
  final String? from;
  final String? to;
  final String? like;

  String sql({String? dayFirst, String? dayLast}) {
    final b = StringBuffer('group_id = ? AND deleted_at IS NULL');
    if (type != null) b.write(' AND type = ?');
    if (categoryIds != null) {
      b.write(' AND category_id IN (${categoryIds!.map((_) => '?').join(',')})');
    }
    if (from != null) b.write(' AND txn_date >= ?');
    if (to != null) b.write(' AND txn_date <= ?');
    if (like != null) b.write(" AND lower(description) LIKE ? ESCAPE '!'");
    if (dayFirst != null) b.write(' AND txn_date >= ? AND txn_date <= ?');
    return b.toString();
  }

  List<Variable> vars({String? dayFirst, String? dayLast}) => <Variable>[
        Variable<String>(groupId),
        if (type != null) Variable<String>(type!),
        if (categoryIds != null)
          for (final id in categoryIds!) Variable<String>(id),
        if (from != null) Variable<String>(from!),
        if (to != null) Variable<String>(to!),
        if (like != null) Variable<String>(like!),
        if (dayFirst != null) ...<Variable>[Variable<String>(dayFirst), Variable<String>(dayLast!)],
      ];
}

/// Transactions on the device database. Port of the backend `TransactionServiceImpl`
/// (docs/transactions/TRANSACTIONS_API.md). The owner is ADMIN, so every row `canModify`.
class LocalTransactionsRepository implements TransactionsRepository {
  LocalTransactionsRepository(this._db, this._me);

  final AppDatabase _db;
  final LocalIdentity _me;

  Future<String> _group(String groupId) async {
    final own = await _db.groupId();
    if (own != groupId) throw const TransactionNotFoundFailure('Group not found');
    return own;
  }

  // ---- validation -----------------------------------------------------------------------------------------------

  int _amount(int? paise) {
    if (paise == null || paise <= 0) {
      throw const TransactionValidationFailure('amount must be more than 0');
    }
    if (paise > maxTransactionPaise) {
      throw TransactionValidationFailure(
          'amount must not be more than ${_plain(maxTransactionPaise)}');
    }
    return paise;
  }

  DateTime _date(DateTime? raw) {
    final today = _day(_db.clock());
    final d = raw == null ? today : _day(raw);
    if (d.isBefore(_minDate)) {
      throw const TransactionValidationFailure('txnDate must not be before 2000-01-01');
    }
    if (d.isAfter(DateTime(today.year + 1, today.month, today.day))) {
      throw const TransactionValidationFailure(
          'txnDate must not be more than 1 year in the future');
    }
    return d;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  String? _description(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;
    if (text.runes.any((c) => c < 0x20 || (c >= 0x7f && c <= 0x9f))) {
      throw const TransactionValidationFailure('description must not contain control characters');
    }
    if (text.runes.length > maxDescriptionLength) {
      throw const TransactionValidationFailure(
          'description must be at most $maxDescriptionLength characters');
    }
    return text;
  }

  String? _likePattern(String? raw) {
    if (raw == null) return null;
    final q = raw.trim();
    if (q.isEmpty) return null;
    if (q.runes.length > maxSearchLength || q.runes.any((c) => c < 0x20 || (c >= 0x7f && c <= 0x9f))) {
      throw const TransactionValidationFailure(
          'q must be at most $maxSearchLength characters and have no control characters');
    }
    final escaped =
        q.toLowerCase().replaceAll('!', '!!').replaceAll('%', '!%').replaceAll('_', '!_');
    return '%$escaped%';
  }

  void _range(DateTime? from, DateTime? to) {
    if (from != null && to != null && _day(from).isAfter(_day(to))) {
      throw const TransactionValidationFailure('from must not be after to');
    }
  }

  ScopedCategory _usable(CategoryScope scope, String? categoryId, CategoryType type) {
    final c = scope.find(categoryId);
    if (c == null) throw const TransactionNotFoundFailure(_categoryNotFound);
    if (c.row.type != type.apiValue) {
      throw TransactionValidationFailure(type == CategoryType.expense
          ? 'An expense needs an EXPENSE category'
          : 'An income needs an INCOME category');
    }
    if (c.archived) throw const TransactionConflictFailure(_categoryArchived);
    if (scope.isHiddenDeep(c)) throw const TransactionConflictFailure(_categoryHidden);
    return c;
  }

  Future<String?> _planFor(String groupId, String type, DateTime date) async {
    if (type != 'EXPENSE') return null;
    final rows = await _db.customSelect(
      "SELECT id FROM plans WHERE group_id = ? AND start_date = ? AND period_type = 'MONTHLY' "
      'AND archived_at IS NULL AND deleted_at IS NULL',
      variables: <Variable>[
        Variable<String>(groupId),
        Variable<String>(monthStart(date.year, date.month)),
      ],
    ).get();
    return rows.isEmpty ? null : rows.first.read<String>('id');
  }

  // ---- mapping --------------------------------------------------------------------------------------------------

  Transaction _toModel(TransactionRow r, CategoryScope scope) {
    final c = scope.find(r.categoryId);
    return Transaction(
      id: r.id,
      groupId: r.groupId,
      type: CategoryType.parse(r.type),
      amountPaise: r.amountPaise,
      date: parseDay(r.txnDate),
      description: r.description,
      categoryId: r.categoryId ?? '',
      parentCategoryId: c?.parentId,
      categoryName: c?.name ?? _uncategorised,
      categoryIcon: c?.icon,
      categoryColor: c?.color,
      createdById: r.userId,
      createdByName: r.userId == _me.userId ? _me.userName : null,
      canModify: true,
      version: r.version,
    );
  }

  Future<TransactionRow?> _find(String groupId, String id) =>
      (_db.select(_db.transactions)
            ..where((t) => t.id.equals(id) & t.groupId.equals(groupId) & t.deletedAt.isNull()))
          .getSingleOrNull();

  Future<TransactionRow> _require(String groupId, String id) async {
    final r = await _find(groupId, id);
    if (r == null) throw const TransactionNotFoundFailure(_notFound);
    return r;
  }

  // ---- create / get ---------------------------------------------------------------------------------------------

  @override
  Future<Transaction> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
  }) =>
      createDated(groupId,
          type: type,
          amountPaise: amountPaise,
          categoryId: categoryId,
          date: date,
          description: description);

  /// Same as [create] but [date] may be null: the txnDate defaults to today (backend rule).
  Future<Transaction> createDated(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    DateTime? date,
    String? description,
    String? recurringRuleId,
  }) async {
    await _group(groupId);
    final amount = _amount(amountPaise);
    final day = _date(date);
    final desc = _description(description);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final cat = _usable(scope, categoryId, type);
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.transactions).insert(TransactionsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            userId: _me.userId,
            planId: Value<String?>(await _planFor(groupId, type.apiValue, day)),
            categoryId: Value<String?>(cat.id),
            type: type.apiValue,
            amountPaise: amount,
            txnDate: isoDay(day),
            description: Value<String?>(desc),
            recurringRuleId: Value<String?>(recurringRuleId),
          ));
      await _db.logChange('transaction', id, 'insert');
      final row = await _require(groupId, id);
      return _toModel(row, scope);
    });
  }

  @override
  Future<Transaction> get(String groupId, String id) async {
    await _group(groupId);
    final row = await _require(groupId, id);
    return _toModel(row, await CategoryScope.load(_db));
  }

  // ---- list -----------------------------------------------------------------------------------------------------

  TransactionRow _rowOf(QueryRow r) => TransactionRow(
        id: r.read<String>('id'),
        createdAt: r.read<int>('created_at'),
        updatedAt: r.read<int>('updated_at'),
        deletedAt: r.read<int?>('deleted_at'),
        version: r.read<int>('version'),
        dirty: r.read<bool>('dirty'),
        groupId: r.read<String>('group_id'),
        userId: r.read<String>('user_id'),
        planId: r.read<String?>('plan_id'),
        categoryId: r.read<String?>('category_id'),
        type: r.read<String>('type'),
        amountPaise: r.read<int>('amount_paise'),
        txnDate: r.read<String>('txn_date'),
        description: r.read<String?>('description'),
        recurringRuleId: r.read<String?>('recurring_rule_id'),
      );

  Future<List<TransactionRow>> _pageRows(LocalTxnFilter f, int page, int size) async {
    final rows = await _db.customSelect(
      'SELECT * FROM transactions WHERE ${f.sql()} ORDER BY txn_date DESC, id DESC LIMIT ? OFFSET ?',
      variables: <Variable>[...f.vars(), Variable<int>(size), Variable<int>(page * size)],
    ).get();
    return <TransactionRow>[for (final r in rows) _rowOf(r)];
  }

  Future<TransactionTotals> _totals(LocalTxnFilter f) async {
    final rows = await _db.customSelect(
      'SELECT type, COUNT(*) AS n, SUM(amount_paise) AS amt FROM transactions WHERE ${f.sql()} GROUP BY type',
      variables: f.vars(),
    ).get();
    var expense = 0;
    var income = 0;
    var count = 0;
    for (final r in rows) {
      count += r.read<int>('n');
      if (r.read<String>('type') == 'EXPENSE') {
        expense += r.read<int>('amt');
      } else {
        income += r.read<int>('amt');
      }
    }
    return TransactionTotals(
        expensePaise: expense, incomePaise: income, netPaise: income - expense, count: count);
  }

  @override
  Future<TransactionPage> list(
    String groupId,
    TransactionFilters filters, {
    int page = 0,
    int size = transactionsPageSize,
  }) async {
    await _group(groupId);
    _range(filters.from, filters.to);
    final like = _likePattern(filters.query);
    if (page < 0 || page > 100000) {
      throw const TransactionValidationFailure('page must be between 0 and 100000');
    }
    if (size < 1 || size > 100) {
      throw const TransactionValidationFailure('size must be between 1 and 100');
    }
    final scope = await CategoryScope.load(_db);
    List<String>? ids;
    if (filters.categoryId != null) {
      if (!scope.byId.containsKey(filters.categoryId)) {
        throw const TransactionNotFoundFailure(_categoryNotFound);
      }
      ids = scope.idsWithChildren(filters.categoryId!);
    }
    final f = LocalTxnFilter(groupId,
        type: filters.type?.apiValue,
        categoryIds: ids,
        from: filters.from == null ? null : isoDay(filters.from!),
        to: filters.to == null ? null : isoDay(filters.to!),
        like: like);
    final totals = await _totals(f);
    final rows = totals.count == 0 || page * size >= totals.count
        ? const <TransactionRow>[]
        : await _pageRows(f, page, size);
    var days = <DayTotal>[];
    if (rows.isNotEmpty) {
      final newest = rows.first.txnDate;
      final oldest = rows.last.txnDate;
      final dr = await _db.customSelect(
        'SELECT txn_date, type, SUM(amount_paise) AS amt FROM transactions WHERE ${f.sql(dayFirst: oldest)} '
        'GROUP BY txn_date, type',
        variables: f.vars(dayFirst: oldest, dayLast: newest),
      ).get();
      final byDay = <String, List<int>>{};
      for (final r in dr) {
        final s = byDay.putIfAbsent(r.read<String>('txn_date'), () => <int>[0, 0]);
        s[r.read<String>('type') == 'EXPENSE' ? 0 : 1] += r.read<int>('amt');
      }
      final keys = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
      days = <DayTotal>[
        for (final k in keys)
          DayTotal(
              date: parseDay(k),
              expensePaise: byDay[k]![0],
              incomePaise: byDay[k]![1],
              netPaise: byDay[k]![1] - byDay[k]![0]),
      ];
    }
    final totalPages = (totals.count + size - 1) ~/ size;
    return TransactionPage(
      items: <Transaction>[for (final r in rows) _toModel(r, scope)],
      page: page,
      size: size,
      totalCount: totals.count,
      totalPages: totalPages,
      hasNext: page + 1 < totalPages,
      totals: totals,
      dayTotals: days,
    );
  }

  /// The last [n] live transactions of the group, newest first (used by the dashboard).
  Future<List<Transaction>> recent(String groupId, int n) async {
    final f = LocalTxnFilter(groupId);
    final scope = await CategoryScope.load(_db);
    return <Transaction>[for (final r in await _pageRows(f, 0, n)) _toModel(r, scope)];
  }

  // ---- update / delete ------------------------------------------------------------------------------------------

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
    await _group(groupId);
    return _db.transaction(() async {
      final t = await _require(groupId, id);
      if (amountPaise == null && categoryId == null && date == null && description == null) {
        throw const TransactionValidationFailure(_nothing);
      }
      final amount = amountPaise == null ? null : _amount(amountPaise);
      final day = date == null ? null : _date(date);
      final desc = _description(description);
      final scope = await CategoryScope.load(_db);
      ScopedCategory? cat;
      if (categoryId != null && categoryId != t.categoryId) {
        cat = _usable(scope, categoryId, CategoryType.parse(t.type));
      }
      if (version != t.version) throw const TransactionConflictFailure(_stale);

      var changed = false;
      var comp = const TransactionsCompanion();
      if (amount != null && amount != t.amountPaise) {
        comp = comp.copyWith(amountPaise: Value<int>(amount));
        changed = true;
      }
      if (cat != null) {
        comp = comp.copyWith(categoryId: Value<String?>(cat.id));
        changed = true;
      }
      if (description != null && desc != t.description) {
        comp = comp.copyWith(description: Value<String?>(desc));
        changed = true;
      }
      if (day != null && isoDay(day) != t.txnDate) {
        comp = comp.copyWith(
          txnDate: Value<String>(isoDay(day)),
          planId: Value<String?>(await _planFor(groupId, t.type, day)),
        );
        changed = true;
      }
      if (changed) {
        await (_db.update(_db.transactions)..where((x) => x.id.equals(id))).write(comp.copyWith(
          updatedAt: Value<int>(_db.nowMs()),
          version: Value<int>(t.version + 1),
          dirty: const Value<bool>(true),
        ));
        await _db.logChange('transaction', id, 'update');
      }
      return _toModel(await _require(groupId, id), scope);
    });
  }

  @override
  Future<void> delete(String groupId, String id) async {
    await _group(groupId);
    await _db.transaction(() async {
      final t = await _require(groupId, id); // a second delete finds nothing: 404
      final now = _db.nowMs();
      await (_db.update(_db.transactions)..where((x) => x.id.equals(id))).write(
        TransactionsCompanion(
          deletedAt: Value<int?>(now),
          updatedAt: Value<int>(now),
          version: Value<int>(t.version + 1),
          dirty: const Value<bool>(true),
        ),
      );
      // The photo goes with the entry.
      await (_db.delete(_db.receipts)..where((r) => r.transactionId.equals(id))).go();
      await _db.logChange('transaction', id, 'delete');
    });
  }

  // ---- summary --------------------------------------------------------------------------------------------------

  @override
  Future<TransactionSummary> summary(String groupId, DateTime from, DateTime to) async {
    await _group(groupId);
    _range(from, to);
    final scope = await CategoryScope.load(_db);
    final f = LocalTxnFilter(groupId, from: isoDay(from), to: isoDay(to));
    final rows = await _db.customSelect(
      'SELECT type, category_id, COUNT(*) AS n, SUM(amount_paise) AS amt FROM transactions '
      'WHERE ${f.sql()} GROUP BY type, category_id',
      variables: f.vars(),
    ).get();
    var expense = 0;
    var income = 0;
    var count = 0;
    final cats = <CategoryTotal>[];
    for (final r in rows) {
      final type = CategoryType.parse(r.read<String>('type'));
      final amt = r.read<int>('amt');
      final n = r.read<int>('n');
      count += n;
      if (type == CategoryType.expense) {
        expense += amt;
      } else {
        income += amt;
      }
      final cid = r.read<String?>('category_id');
      final c = scope.find(cid);
      cats.add(CategoryTotal(
        type: type,
        categoryId: cid ?? '',
        parentCategoryId: c?.parentId,
        categoryName: c?.name ?? _uncategorised,
        categoryIcon: c?.icon,
        categoryColor: c?.color,
        amountPaise: amt,
        count: n,
      ));
    }
    cats.sort((a, b) {
      if (a.type != b.type) return a.type == CategoryType.expense ? -1 : 1;
      final m = b.amountPaise.compareTo(a.amountPaise);
      if (m != 0) return m;
      final n = a.categoryName.toLowerCase().compareTo(b.categoryName.toLowerCase());
      return n != 0 ? n : a.categoryId.compareTo(b.categoryId);
    });
    return TransactionSummary(
      from: from,
      to: to,
      totals: TransactionTotals(
          expensePaise: expense, incomePaise: income, netPaise: income - expense, count: count),
      categories: cats,
    );
  }
}
