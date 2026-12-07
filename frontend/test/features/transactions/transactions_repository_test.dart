import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _env(Object? data) =>
    <String, dynamic>{'success': true, 'message': 'OK', 'data': data};

Map<String, dynamic> _txn({
  String id = 't1',
  String type = 'EXPENSE',
  Object amount = 250.5,
  String date = '2026-11-10',
  String? description = 'Weekly vegetables',
  bool canModify = true,
  int version = 3,
}) =>
    <String, dynamic>{
      'id': id,
      'groupId': 'g1',
      'planId': 'p1',
      'type': type,
      'amount': amount,
      'txnDate': date,
      'description': description,
      'categoryId': 'c1',
      'parentCategoryId': null,
      'categoryName': 'Groceries',
      'categoryIcon': 'shopping_cart',
      'categoryColor': '#10B981',
      'createdBy': <String, dynamic>{'id': 'u1', 'name': 'Asha'},
      'canModify': canModify,
      'version': version,
      'createdAt': '2026-11-10T08:00:00Z',
      'updatedAt': '2026-11-10T08:00:00Z',
      'receiptUrl': null,
      'recurring': false,
      'recurrenceRule': null,
    };

Map<String, dynamic> _page({
  List<Map<String, dynamic>>? items,
  bool hasNext = true,
}) =>
    <String, dynamic>{
      'items': items ?? <Map<String, dynamic>>[_txn()],
      'page': 0,
      'size': 20,
      'totalCount': 134,
      'totalPages': 7,
      'hasNext': hasNext,
      'totals': <String, dynamic>{
        'expense': 35.3,
        'income': 101.0,
        'net': 65.7,
        'count': 5,
      },
      'dayTotals': <Map<String, dynamic>>[
        <String, dynamic>{
          'date': '2026-11-10',
          'expense': 30.3,
          'income': 100.0,
          'net': 69.7,
        },
      ],
    };

({HttpTransactionsRepository repo, FakeAdapter adapter}) _make(
    FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = adapter;
  return (repo: HttpTransactionsRepository(dio), adapter: adapter);
}

Future<ResponseBody> _fail(int status, String message) async =>
    ResponseBody.fromString(
      '{"success":false,"message":"$message","data":null}',
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );

void main() {
  group('list', () {
    test('GET with every filter, paging and exact paise parsing', () async {
      final t = _make((o) async => jsonBody(_env(_page()), 200));
      final page = await t.repo.list(
        'g1',
        TransactionFilters(
          type: CategoryType.income,
          categoryId: 'c9',
          from: DateTime(2026, 11, 1),
          to: DateTime(2026, 11, 30),
          query: '  veg  ',
        ),
        page: 2,
        size: 10,
      );
      final r = t.adapter.requests.single;
      expect(r.method, 'GET');
      expect(r.path, '/api/v1/groups/g1/transactions');
      expect(r.queryParameters, <String, dynamic>{
        'type': 'INCOME',
        'categoryId': 'c9',
        'from': '2026-11-01',
        'to': '2026-11-30',
        'q': 'veg',
        'page': 2,
        'size': 10,
      });
      expect(page.items.single.amountPaise, 25050);
      expect(page.items.single.date, DateTime(2026, 11, 10));
      expect(page.items.single.createdByName, 'Asha');
      expect(page.items.single.canModify, isTrue);
      expect(page.items.single.version, 3);
      expect(page.hasNext, isTrue);
      expect(page.totalCount, 134);
      // 35.30 + 101.00 = 65.70 stays exact in paise.
      expect(page.totals.expensePaise, 3530);
      expect(page.totals.incomePaise, 10100);
      expect(page.totals.netPaise, 6570);
      expect(page.totals.count, 5);
      expect(page.dayTotals.single.netPaise, 6970);
      expect(page.dayTotals.single.date, DateTime(2026, 11, 10));
    });

    test('no filters sends only page and size', () async {
      final t = _make((o) async => jsonBody(_env(_page()), 200));
      await t.repo.list('g1', TransactionFilters.none);
      expect(t.adapter.requests.single.queryParameters,
          <String, dynamic>{'page': 0, 'size': transactionsPageSize});
    });

    test('a blank query is not sent', () async {
      final t = _make((o) async => jsonBody(_env(_page()), 200));
      await t.repo.list('g1', const TransactionFilters(query: '   '));
      expect(t.adapter.requests.single.queryParameters.containsKey('q'),
          isFalse);
    });

    test('malformed body is an ApiFormatException', () async {
      final t = _make((o) async => jsonBody(_env(<String, dynamic>{}), 200));
      expect(t.repo.list('g1', TransactionFilters.none),
          throwsA(isA<ApiFormatException>()));
    });
  });

  group('create', () {
    test('POST sends type, amount, categoryId, txnDate, description only',
        () async {
      final t = _make((o) async => jsonBody(_env(_txn()), 201));
      final created = await t.repo.create(
        'g1',
        type: CategoryType.expense,
        amountPaise: 79999,
        categoryId: 'c1',
        date: DateTime(2026, 11, 5),
        description: '  Veg  ',
      );
      final r = t.adapter.requests.single;
      expect(r.method, 'POST');
      expect(r.path, '/api/v1/groups/g1/transactions');
      expect(r.data, <String, dynamic>{
        'type': 'EXPENSE',
        'amount': 799.99,
        'categoryId': 'c1',
        'txnDate': '2026-11-05',
        'description': 'Veg',
      });
      expect((r.data as Map).containsKey('planId'), isFalse);
      expect(created.id, 't1');
    });

    test('blank description is omitted; whole rupees go as integers',
        () async {
      final t = _make((o) async => jsonBody(_env(_txn()), 201));
      await t.repo.create('g1',
          type: CategoryType.income,
          amountPaise: 100000,
          categoryId: 'c2',
          date: DateTime(2026, 1, 2),
          description: '   ');
      expect(t.adapter.requests.single.data, <String, dynamic>{
        'type': 'INCOME',
        'amount': 1000,
        'categoryId': 'c2',
        'txnDate': '2026-01-02',
      });
    });
  });

  group('get, update, delete, summary', () {
    test('GET one', () async {
      final t = _make((o) async => jsonBody(_env(_txn(id: 'x')), 200));
      final got = await t.repo.get('g1', 'x');
      expect(t.adapter.requests.single.path,
          '/api/v1/groups/g1/transactions/x');
      expect(got.id, 'x');
    });

    test('PATCH sends the version and only the given fields', () async {
      final t = _make((o) async => jsonBody(_env(_txn()), 200));
      await t.repo.update('g1', 't1',
          version: 3, amountPaise: 1050, date: DateTime(2026, 11, 9));
      final r = t.adapter.requests.single;
      expect(r.method, 'PATCH');
      expect(r.data, <String, dynamic>{
        'version': 3,
        'amount': 10.5,
        'txnDate': '2026-11-09',
      });
    });

    test('PATCH with an empty description clears it', () async {
      final t = _make((o) async => jsonBody(_env(_txn()), 200));
      await t.repo.update('g1', 't1', version: 0, description: '  ');
      expect(t.adapter.requests.single.data,
          <String, dynamic>{'version': 0, 'description': ''});
    });

    test('DELETE', () async {
      final t = _make((o) async => jsonBody(_env(null), 200));
      await t.repo.delete('g1', 't1');
      expect(t.adapter.requests.single.method, 'DELETE');
      expect(t.adapter.requests.single.path,
          '/api/v1/groups/g1/transactions/t1');
    });

    test('summary sends from and to and parses category rows', () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{
            'from': '2026-11-01',
            'to': '2026-11-30',
            'totals': <String, dynamic>{
              'expense': 580.5,
              'income': 5250.0,
              'net': 4669.5,
              'count': 6,
            },
            'categories': <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'EXPENSE',
                'categoryId': 'c1',
                'parentCategoryId': 'p1',
                'categoryName': 'Petrol',
                'categoryIcon': 'local_gas_station',
                'categoryColor': '#3B82F6',
                'amount': 400.0,
                'count': 1,
              },
            ],
          }),
          200));
      final s = await t.repo
          .summary('g1', DateTime(2026, 11, 1), DateTime(2026, 11, 30));
      final r = t.adapter.requests.single;
      expect(r.path, '/api/v1/groups/g1/transactions/summary');
      expect(r.queryParameters,
          <String, dynamic>{'from': '2026-11-01', 'to': '2026-11-30'});
      expect(s.totals.netPaise, 466950);
      expect(s.categories.single.amountPaise, 40000);
      expect(s.categories.single.parentCategoryId, 'p1');
    });
  });

  group('error mapping', () {
    Future<Object> failure(int status, String message) async {
      final t = _make((o) => _fail(status, message));
      try {
        await t.repo.get('g1', 'x');
      } catch (e) {
        return e;
      }
      throw StateError('no failure');
    }

    test('400 validation keeps the server message', () async {
      final e = await failure(400, 'amount must be more than 0');
      expect(e, isA<TransactionValidationFailure>());
      expect(e.toString(), 'amount must be more than 0');
    });

    test('401 is unauthenticated', () async {
      expect(await failure(401, 'x'), isA<TransactionUnauthenticatedFailure>());
    });

    test('403 forbidden keeps the message', () async {
      final e = await failure(403, 'You can only change your own transactions');
      expect(e, isA<TransactionForbiddenFailure>());
      expect(e.toString(), 'You can only change your own transactions');
    });

    test('404 kinds are told apart by the leading word', () async {
      final g = await failure(404, 'Group not found');
      final t = await failure(404, 'Transaction not found');
      final c = await failure(404, 'Category not found');
      expect((g as TransactionNotFoundFailure).isGroupMissing, isTrue);
      expect((t as TransactionNotFoundFailure).isTransactionMissing, isTrue);
      expect((c as TransactionNotFoundFailure).isCategoryMissing, isTrue);
      expect(t.isGroupMissing, isFalse);
    });

    test('409 stale version is recognised, a category 409 is not stale',
        () async {
      final stale = await failure(409,
          'This transaction was changed by someone else. Reload it and try again');
      final cat = await failure(409, 'That category is archived');
      expect((stale as TransactionConflictFailure).isStale, isTrue);
      expect((cat as TransactionConflictFailure).isStale, isFalse);
    });

    test('5xx is unavailable', () async {
      expect(await failure(500, 'boom'), isA<TransactionUnavailableFailure>());
    });
  });

  group('models', () {
    test('title falls back to the category name; signed amount', () {
      final blank = Transaction.fromJson(_txn(description: '  '));
      expect(blank.title, 'Groceries');
      expect(blank.signedPaise, -25050);
      final inc = Transaction.fromJson(_txn(type: 'income', amount: 12));
      expect(inc.isIncome, isTrue);
      expect(inc.signedPaise, 1200);
    });

    test('a legacy row without category reads as Uncategorised', () {
      final j = _txn()
        ..['categoryId'] = null
        ..['categoryName'] = null;
      final t = Transaction.fromJson(j);
      expect(t.categoryName, 'Uncategorised');
    });

    test('filters: equality ignores the display name, extraCount', () {
      const a = TransactionFilters(categoryId: 'c', categoryName: 'A');
      const b = TransactionFilters(categoryId: 'c', categoryName: 'B');
      expect(a, b);
      expect(a.extraCount, 1);
      expect(
          TransactionFilters(from: DateTime(2026), to: DateTime(2026, 2))
              .extraCount,
          1);
      expect(TransactionFilters.none.isActive, isFalse);
      expect(const TransactionFilters(query: 'x').isActive, isTrue);
      expect(a.copyWith(categoryId: null).categoryId, isNull);
    });

    test('isoDate round trip', () {
      expect(isoDate(DateTime(2026, 2, 3)), '2026-02-03');
      expect(parseIsoDate('2026-02-03'), DateTime(2026, 2, 3));
      expect(() => parseIsoDate('nope'), throwsA(isA<ApiFormatException>()));
    });
  });
}
