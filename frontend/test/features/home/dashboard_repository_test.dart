import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _env(Object? data) =>
    <String, dynamic>{'success': true, 'message': 'OK', 'data': data};

Map<String, dynamic> _txn({String id = 't1'}) => <String, dynamic>{
      'id': id,
      'groupId': 'g1',
      'planId': 'p1',
      'type': 'EXPENSE',
      'amount': 250.5,
      'txnDate': '2026-11-10',
      'description': 'Weekly vegetables',
      'categoryId': 'c1',
      'parentCategoryId': null,
      'categoryName': 'Groceries',
      'categoryIcon': 'shopping_cart',
      'categoryColor': '#10B981',
      'createdBy': <String, dynamic>{'id': 'u1', 'name': 'Asha'},
      'canModify': true,
      'version': 3,
    };

Map<String, dynamic> _dashboard({
  Object? budget = const _Default(),
  List<Map<String, dynamic>>? top,
  List<Map<String, dynamic>>? alerts,
  List<Map<String, dynamic>>? recent,
}) =>
    <String, dynamic>{
      'month': '2026-11',
      'totals': <String, dynamic>{
        'income': 5000.0,
        'expense': 1800.1,
        'net': 3199.9,
      },
      'budget': budget is _Default
          ? <String, dynamic>{
              'planId': 'p1',
              'planName': 'November 2026 budget',
              'totalAmount': 10000.0,
              'spentAmount': 1800.1,
              'remainingAmount': 8199.9,
              'percentUsed': 18.0,
              'status': 'OK',
            }
          : budget,
      'topCategories': top ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'categoryId': 'c1',
              'categoryName': 'Groceries',
              'categoryIcon': 'shopping_cart',
              'categoryColor': '#10B981',
              'spentAmount': 850.0,
              'allocatedAmount': 1000.0,
              'percentUsed': 85.0,
              'alertThresholdPct': 80,
              'status': 'NEARING',
            },
            <String, dynamic>{
              'categoryId': 'c2',
              'categoryName': 'Travel',
              'categoryIcon': null,
              'categoryColor': null,
              'spentAmount': 99.99,
              'allocatedAmount': null,
              'percentUsed': null,
              'alertThresholdPct': null,
              'status': null,
            },
          ],
      'recent': recent ?? <Map<String, dynamic>>[_txn()],
      'alerts': alerts ?? <Map<String, dynamic>>[],
    };

class _Default {
  const _Default();
}

({HttpDashboardRepository repo, FakeAdapter adapter}) _make(
    FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = adapter;
  return (repo: HttpDashboardRepository(dio), adapter: adapter);
}

ResponseBody _err(int status, String message) => jsonBody(
    <String, dynamic>{'success': false, 'message': message, 'data': null},
    status);

void main() {
  group('request', () {
    test('GET /groups/{gid}/dashboard?month=YYYY-MM', () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      await t.repo.load('g1', month: const PlanMonth(2026, 11));
      final r = t.adapter.requests.single;
      expect(r.method, 'GET');
      expect(r.path, '/api/v1/groups/g1/dashboard');
      expect(r.queryParameters, <String, dynamic>{'month': '2026-11'});
    });

    test('month is optional: no query parameter without it', () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      await t.repo.load('g1');
      expect(t.adapter.requests.single.queryParameters, isEmpty);
    });

    test('a single-digit month is zero padded', () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      await t.repo.load('g1', month: const PlanMonth(2026, 3));
      expect(t.adapter.requests.single.queryParameters['month'], '2026-03');
    });
  });

  group('parsing', () {
    test('money is exact paise (1800.10 and 3199.90 have no binary error)',
        () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      final d = await t.repo.load('g1');
      expect(d.month, const PlanMonth(2026, 11));
      expect(d.totals.incomePaise, 500000);
      expect(d.totals.expensePaise, 180010);
      expect(d.totals.netPaise, 319990);
      final b = d.budget!;
      expect(b.planId, 'p1');
      expect(b.planName, 'November 2026 budget');
      expect(b.totalPaise, 1000000);
      expect(b.spentPaise, 180010);
      expect(b.remainingPaise, 819990);
      expect(b.percentUsed, 18.0);
      expect(b.percentLabel, 18);
      expect(b.status, BudgetStatus.ok);
      expect(b.isOver, isFalse);
    });

    test('budget null means no plan; alerts are empty', () async {
      final t =
          _make((o) async => jsonBody(_env(_dashboard(budget: null)), 200));
      final d = await t.repo.load('g1');
      expect(d.budget, isNull);
      expect(d.alerts, isEmpty);
    });

    test('top categories: budgeted and unbudgeted rows', () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      final d = await t.repo.load('g1');
      expect(d.topCategories, hasLength(2));
      final g = d.topCategories[0];
      expect(g.categoryName, 'Groceries');
      expect(g.spentPaise, 85000);
      expect(g.allocatedPaise, 100000);
      expect(g.percentLabel, 85);
      expect(g.alertThresholdPct, 80);
      expect(g.status, BudgetStatus.nearing);
      expect(g.isBudgeted, isTrue);
      expect(g.fraction, 0.85);
      final u = d.topCategories[1];
      expect(u.spentPaise, 9999);
      expect(u.allocatedPaise, isNull);
      expect(u.status, isNull);
      expect(u.isBudgeted, isFalse);
      expect(u.fraction, 0);
      expect(u.categoryIcon, isNull);
    });

    test('recent rows are full transactions with canModify', () async {
      final t = _make((o) async => jsonBody(_env(_dashboard()), 200));
      final d = await t.repo.load('g1');
      final r = d.recent.single;
      expect(r.id, 't1');
      expect(r.amountPaise, 25050);
      expect(r.categoryName, 'Groceries');
      expect(r.createdByName, 'Asha');
      expect(r.canModify, isTrue);
      expect(r.version, 3);
      expect(r.date, DateTime(2026, 11, 10));
    });

    test('alerts keep the server order and the overspend is exact', () async {
      final t = _make((o) async => jsonBody(
          _env(_dashboard(alerts: <Map<String, dynamic>>[
            <String, dynamic>{
              'categoryId': 'c3',
              'categoryName': 'Dining out',
              'categoryIcon': 'restaurant',
              'categoryColor': '#EF4444',
              'spentAmount': 600.05,
              'allocatedAmount': 500.0,
              'percentUsed': 120.01,
              'alertThresholdPct': 90,
              'status': 'OVER',
            },
            <String, dynamic>{
              'categoryId': 'c1',
              'categoryName': 'Groceries',
              'spentAmount': 850.0,
              'allocatedAmount': 1000.0,
              'percentUsed': 85.0,
              'alertThresholdPct': 80,
              'status': 'NEARING',
            },
          ])),
          200));
      final d = await t.repo.load('g1');
      expect(d.alerts.map((a) => a.status),
          <BudgetStatus?>[BudgetStatus.over, BudgetStatus.nearing]);
      expect(d.alerts.first.overByPaise, 10005);
      expect(d.alerts.first.fraction, 1.0);
      expect(d.alerts.last.overByPaise, 0);
    });

    test('over budget: negative remaining and the over flag', () async {
      final t = _make((o) async => jsonBody(
          _env(_dashboard(budget: <String, dynamic>{
            'planId': 'p1',
            'planName': 'P',
            'totalAmount': 1000.0,
            'spentAmount': 1200.5,
            'remainingAmount': -200.5,
            'percentUsed': 120.05,
            'status': 'OVER',
          })),
          200));
      final b = (await t.repo.load('g1')).budget!;
      expect(b.remainingPaise, -20050);
      expect(b.isOver, isTrue);
      expect(b.percentLabel, 120);
      expect(b.fraction, 1.0);
    });

    test('a plan total of 0 has no percent and an empty bar', () async {
      final t = _make((o) async => jsonBody(
          _env(_dashboard(budget: <String, dynamic>{
            'planId': 'p1',
            'planName': 'P',
            'totalAmount': 0,
            'spentAmount': 0,
            'remainingAmount': 0,
            'percentUsed': null,
            'status': 'OK',
          })),
          200));
      final b = (await t.repo.load('g1')).budget!;
      expect(b.percentUsed, isNull);
      expect(b.percentLabel, 0);
      expect(b.fraction, 0);
    });

    test('an empty month is a normal response with zeros', () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{
            'month': '2026-11',
            'totals': <String, dynamic>{
              'income': 0.0,
              'expense': 0.0,
              'net': 0.0
            },
            'budget': null,
            'topCategories': <Object>[],
            'recent': <Object>[],
            'alerts': <Object>[],
          }),
          200));
      final d = await t.repo.load('g1');
      expect(d.totals.netPaise, 0);
      expect(d.topCategories, isEmpty);
      expect(d.recent, isEmpty);
    });

    test('negative net is kept', () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{
            ..._dashboard(),
            'totals': <String, dynamic>{
              'income': 0,
              'expense': 12.5,
              'net': -12.5
            },
          }),
          200));
      expect((await t.repo.load('g1')).totals.netPaise, -1250);
    });

    test('a malformed body is an ApiFormatException', () async {
      for (final body in <Object?>[
        _env(<String, dynamic>{'month': 'nope'}),
        _env(<String, dynamic>{..._dashboard(), 'totals': null}),
        _env(<String, dynamic>{..._dashboard(), 'topCategories': null}),
        _env(<String, dynamic>{..._dashboard(), 'status': 1, 'recent': 'x'}),
        <String, dynamic>{'data': null},
      ]) {
        final t = _make((o) async => jsonBody(body!, 200));
        await expectLater(
            t.repo.load('g1'), throwsA(isA<ApiFormatException>()));
      }
    });
  });

  group('errors', () {
    test('400 is a validation failure with the server message', () async {
      final t = _make((o) async =>
          _err(400, 'month must look like YYYY-MM (for example 2026-11)'));
      await expectLater(
        t.repo.load('g1'),
        throwsA(isA<DashboardValidationFailure>().having((e) => e.message,
            'message', 'month must look like YYYY-MM (for example 2026-11)')),
      );
    });

    test('401 is unauthenticated', () async {
      final t = _make((o) async => _err(401, 'Unauthorized'));
      await expectLater(
          t.repo.load('g1'), throwsA(isA<DashboardUnauthenticatedFailure>()));
    });

    test('404 Group not found is a group-missing failure', () async {
      final t = _make((o) async => _err(404, 'Group not found'));
      await expectLater(
        t.repo.load('g1'),
        throwsA(isA<DashboardNotFoundFailure>()
            .having((e) => e.isGroupMissing, 'isGroupMissing', isTrue)),
      );
    });

    test('5xx is unavailable', () async {
      final t = _make((o) async => _err(500, 'boom'));
      await expectLater(
          t.repo.load('g1'), throwsA(isA<DashboardUnavailableFailure>()));
    });

    test('a network error is unavailable with a friendly message', () async {
      final t = _make((o) async => throw DioException(
          requestOptions: o, type: DioExceptionType.connectionError));
      await expectLater(
        t.repo.load('g1'),
        throwsA(isA<DashboardUnavailableFailure>().having(
            (e) => e.toString(), 'message', contains('Could not connect'))),
      );
    });
  });
}
