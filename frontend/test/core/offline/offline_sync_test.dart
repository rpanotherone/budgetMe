import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spenticals/core/offline/cache_interceptor.dart';
import 'package:spenticals/core/offline/offline_cache.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/syncing_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// A server that can be switched off.
class _Server implements HttpClientAdapter {
  bool down = false;
  int refuse = 0;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (down) {
      throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
    }
    requests.add(o);
    if (refuse != 0) return _json(refuse, <String, Object?>{'message': 'Category not found'});
    if (o.method == 'GET') {
      return _json(200, <String, Object?>{
        'data': <String, Object?>{
          'items': <Object?>[_txn('s1', 10)],
          'totals': <String, Object?>{'expense': 10, 'income': 0, 'net': -10, 'count': 1},
          'dayTotals': <Object?>[
            <String, Object?>{'date': '2026-12-10', 'expense': 10, 'income': 0, 'net': -10},
          ],
        },
      });
    }
    return _json(o.method == 'POST' ? 201 : 200, <String, Object?>{'data': _txn('new', 25)});
  }

  Map<String, Object?> _txn(String id, int amount) => <String, Object?>{
        'id': id,
        'groupId': 'g',
        'type': 'EXPENSE',
        'amount': amount,
        'txnDate': '2026-12-10',
        'categoryId': 'c',
        'categoryName': 'Dining',
        'version': 0,
      };

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Server server;
  late SyncingTransactionsRepository repo;
  late Outbox outbox;
  final date = DateTime(2026, 12, 10);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    server = _Server();
    const cache = OfflineCache();
    final dio = Dio(BaseOptions(baseUrl: 'http://test'))
      ..httpClientAdapter = server
      ..interceptors.add(OfflineCacheInterceptor(cache: cache, scope: 'p1'));
    outbox = Outbox(cache, 'p1');
    repo = SyncingTransactionsRepository(HttpTransactionsRepository(dio), outbox,
        categoryName: (_, __) async => 'Dining');
  });

  Future<Transaction> add() =>
      repo.create('g', type: CategoryType.expense, amountPaise: 2500, categoryId: 'c', date: date);

  test('without a connection the last answer is shown again', () async {
    await repo.list('g', TransactionFilters.none);
    server.down = true;

    final page = await repo.list('g', TransactionFilters.none);
    expect(page.items.single.id, 's1');
  });

  test('an entry added offline shows at once and is sent once with its key', () async {
    await repo.list('g', TransactionFilters.none);
    server.down = true;

    final added = await add();
    expect(isPendingId(added.id), isTrue);
    final page = await repo.list('g', TransactionFilters.none);
    expect(page.items.map((t) => t.amountPaise), <int>[2500, 1000]);
    expect(page.totals.expensePaise, 3500);
    expect(page.dayTotals.single.netPaise, -3500);

    await repo.flush();
    expect(await outbox.items(), hasLength(1), reason: 'still offline');

    server
      ..down = false
      ..requests.clear();
    await Future.wait(<Future<void>>[repo.flush(), repo.flush()]);
    expect(await outbox.items(), isEmpty);
    final posts = server.requests.where((r) => r.method == 'POST').toList();
    expect(posts, hasLength(1));
    expect('pending:${posts.single.headers['Idempotency-Key']}', added.id);
  });

  test('a waiting entry can be changed or removed before it is sent', () async {
    server.down = true;
    final added = await add();

    await repo.update('g', added.id, version: 0, amountPaise: 900);
    expect((await repo.get('g', added.id)).amountPaise, 900);

    await repo.delete('g', added.id);
    expect(await outbox.items(), isEmpty);
  });

  test('deleting a saved entry offline hides it until it is sent', () async {
    await repo.list('g', TransactionFilters.none);
    server.down = true;
    await repo.delete('g', 's1');

    expect((await repo.list('g', TransactionFilters.none)).items, isEmpty);
    server.down = false;
    await repo.flush();
    expect(server.requests.last.method, 'DELETE');
    expect(await outbox.items(), isEmpty);
  });

  test('a change the server refuses is kept with the reason and not sent again', () async {
    server.down = true;
    await add();
    server
      ..down = false
      ..refuse = 404;

    await repo.flush();
    expect((await outbox.items()).single.error, 'Category not found');
    final sent = server.requests.length;
    await repo.flush();
    expect(server.requests.length, sent);
  });

  test('removing a profile removes its saved data and queue', () async {
    await repo.list('g', TransactionFilters.none);
    server.down = true;
    await add();
    await const OfflineCache().clear('p1');

    expect(await outbox.items(), isEmpty);
    await expectLater(repo.list('g', TransactionFilters.none), throwsA(anything));
  });
}
