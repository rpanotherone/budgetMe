import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:uuid/uuid.dart';

const String _pendingPrefix = 'pending:';

/// What an entry added offline is called until the server has it.
bool isPendingId(String id) => id.startsWith(_pendingPrefix);

/// The transactions of an online profile. A change that cannot reach the server is queued and sent later by [flush];
/// entries still waiting show in the list (and in its totals) so nothing seems lost.
class SyncingTransactionsRepository implements TransactionsRepository {
  SyncingTransactionsRepository(this._http, this._outbox, {this.categoryName, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final HttpTransactionsRepository _http;
  final Outbox _outbox;

  /// The name to show for a waiting entry (from the categories already on the phone).
  final Future<String?> Function(String groupId, String categoryId)? categoryName;
  final DateTime Function() _clock;

  Future<void>? _flushing;

  @override
  Future<Transaction> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
  }) async {
    final key = const Uuid().v4();
    try {
      return await _http.create(groupId,
          type: type,
          amountPaise: amountPaise,
          categoryId: categoryId,
          date: date,
          description: description,
          idempotencyKey: key);
    } on TransactionUnavailableFailure {
      final name = await categoryName?.call(groupId, categoryId);
      final item = OutboxItem(
        key: key,
        action: OutboxAction.create,
        groupId: groupId,
        atMs: _clock().millisecondsSinceEpoch,
        label: 'Add ${name ?? 'entry'} ${formatPaise(amountPaise)}',
        fields: <String, dynamic>{
          'type': type.apiValue,
          'amountPaise': amountPaise,
          'categoryId': categoryId,
          'categoryName': name,
          'date': isoDate(date),
          'description': description,
        },
      );
      await _outbox.add(item);
      return _pending(item);
    }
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
    final changes = <String, dynamic>{
      if (amountPaise != null) 'amountPaise': amountPaise,
      if (categoryId != null) 'categoryId': categoryId,
      if (date != null) 'date': isoDate(date),
      if (description != null) 'description': description,
    };
    if (isPendingId(id)) {
      // Not sent yet: change what will be sent.
      final item = await _waiting(id);
      final changed = item.copyWith(fields: <String, dynamic>{
        ...item.fields,
        ...changes,
        if (categoryId != null) 'categoryName': await categoryName?.call(groupId, categoryId),
      });
      await _outbox.replace(changed);
      return _pending(changed);
    }
    try {
      return await _http.update(groupId, id,
          version: version,
          amountPaise: amountPaise,
          categoryId: categoryId,
          date: date,
          description: description);
    } on TransactionUnavailableFailure {
      // The saved copy of the entry, so the caller gets something true to show.
      final current = await _http.get(groupId, id);
      await _outbox.add(OutboxItem(
        key: const Uuid().v4(),
        action: OutboxAction.update,
        groupId: groupId,
        transactionId: id,
        atMs: _clock().millisecondsSinceEpoch,
        label: 'Change ${current.categoryName} ${formatPaise(amountPaise ?? current.amountPaise)}',
        fields: <String, dynamic>{...changes, 'version': version},
      ));
      return current;
    }
  }

  @override
  Future<void> delete(String groupId, String id) async {
    if (isPendingId(id)) {
      await _outbox.remove(id.substring(_pendingPrefix.length));
      return;
    }
    try {
      await _http.delete(groupId, id);
    } on TransactionUnavailableFailure {
      await _outbox.add(OutboxItem(
        key: const Uuid().v4(),
        action: OutboxAction.delete,
        groupId: groupId,
        transactionId: id,
        atMs: _clock().millisecondsSinceEpoch,
        label: 'Delete an entry',
      ));
    }
  }

  @override
  Future<Transaction> get(String groupId, String id) async =>
      isPendingId(id) ? _pending(await _waiting(id)) : await _http.get(groupId, id);

  @override
  Future<TransactionPage> list(
    String groupId,
    TransactionFilters filters, {
    int page = 0,
    int size = transactionsPageSize,
  }) async {
    final waiting = (await _outbox.items()).where((i) => i.groupId == groupId && i.error == null).toList();
    TransactionPage server;
    try {
      server = await _http.list(groupId, filters, page: page, size: size);
    } on TransactionUnavailableFailure {
      if (page > 0 || !waiting.any((i) => i.action == OutboxAction.create)) rethrow;
      server = TransactionPage(
        items: const <Transaction>[],
        page: 0,
        size: size,
        totalCount: 0,
        totalPages: 0,
        hasNext: false,
        totals: TransactionTotals.zero,
        dayTotals: const <DayTotal>[],
      );
    }
    if (waiting.isEmpty) return server;

    final deleted = <String>{
      for (final i in waiting)
        if (i.action == OutboxAction.delete) i.transactionId!,
    };
    final added = page > 0
        ? <Transaction>[]
        : <Transaction>[
            for (final i in waiting)
              if (i.action == OutboxAction.create) _pending(i),
          ].where((t) => _matches(t, filters)).toList();

    var expense = server.totals.expensePaise;
    var income = server.totals.incomePaise;
    final days = <DateTime, DayTotal>{for (final d in server.dayTotals) d.date: d};
    for (final t in added) {
      final isIncome = t.type == CategoryType.income;
      isIncome ? income += t.amountPaise : expense += t.amountPaise;
      final day = days[t.date];
      if (day != null) {
        days[t.date] = DayTotal(
          date: t.date,
          expensePaise: day.expensePaise + (isIncome ? 0 : t.amountPaise),
          incomePaise: day.incomePaise + (isIncome ? t.amountPaise : 0),
          netPaise: day.netPaise + t.signedPaise,
        );
      }
    }
    final items = <Transaction>[...added, ...server.items.where((t) => !deleted.contains(t.id))]
      ..sort((a, b) => b.date.compareTo(a.date));
    return TransactionPage(
      items: items,
      page: server.page,
      size: server.size,
      totalCount: server.totalCount + added.length,
      totalPages: server.totalPages,
      hasNext: server.hasNext,
      totals: TransactionTotals(
        expensePaise: expense,
        incomePaise: income,
        netPaise: income - expense,
        count: server.totals.count + added.length,
      ),
      dayTotals: days.values.toList(),
    );
  }

  @override
  Future<TransactionSummary> summary(String groupId, DateTime from, DateTime to) =>
      _http.summary(groupId, from, to);

  /// Sends what is waiting, oldest first. Stops at the first sign of no connection; a change the server refuses is
  /// kept with its reason. Calls made while one is running share it.
  Future<void> flush() => _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<void> _flush() async {
    for (final item in await _outbox.items()) {
      if (item.error != null) continue;
      final f = item.fields;
      try {
        switch (item.action) {
          case OutboxAction.create:
            await _http.create(item.groupId,
                type: CategoryType.parse(f['type']),
                amountPaise: f['amountPaise'] as int,
                categoryId: f['categoryId'] as String,
                date: parseIsoDate(f['date']),
                description: f['description'] as String?,
                idempotencyKey: item.key);
          case OutboxAction.update:
            await _http.update(item.groupId, item.transactionId!,
                version: f['version'] as int,
                amountPaise: f['amountPaise'] as int?,
                categoryId: f['categoryId'] as String?,
                date: f['date'] == null ? null : parseIsoDate(f['date']),
                description: f['description'] as String?);
          case OutboxAction.delete:
            await _http.delete(item.groupId, item.transactionId!);
        }
      } on TransactionUnavailableFailure {
        return;
      } on TransactionUnauthenticatedFailure {
        return;
      } on TransactionFailure catch (e) {
        // Already gone is what a delete wanted.
        if (!(item.action == OutboxAction.delete && e is TransactionNotFoundFailure)) {
          await _outbox.replace(item.copyWith(error: e.message));
          continue;
        }
      }
      await _outbox.remove(item.key);
    }
  }

  Future<OutboxItem> _waiting(String id) async {
    final key = id.substring(_pendingPrefix.length);
    for (final i in await _outbox.items()) {
      if (i.key == key) return i;
    }
    throw const TransactionNotFoundFailure('Transaction not found');
  }

  Transaction _pending(OutboxItem i) => Transaction(
        id: '$_pendingPrefix${i.key}',
        groupId: i.groupId,
        type: CategoryType.parse(i.fields['type']),
        amountPaise: i.fields['amountPaise'] as int,
        date: parseIsoDate(i.fields['date']),
        categoryId: i.fields['categoryId'] as String,
        categoryName: i.fields['categoryName'] as String? ?? 'Uncategorised',
        description: i.fields['description'] as String?,
        createdByName: 'Waiting to sync',
        canModify: true,
        version: 0,
      );

  bool _matches(Transaction t, TransactionFilters f) {
    final q = f.query.trim().toLowerCase();
    return (f.type == null || f.type == t.type) &&
        (f.categoryId == null || f.categoryId == t.categoryId) &&
        (f.from == null || !t.date.isBefore(f.from!)) &&
        (f.to == null || !t.date.isAfter(f.to!)) &&
        (q.isEmpty ||
            (t.description ?? '').toLowerCase().contains(q) ||
            t.categoryName.toLowerCase().contains(q));
  }
}
