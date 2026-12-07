import 'dart:convert';

import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _env(Object? data, {String message = 'OK'}) =>
    <String, dynamic>{'success': true, 'message': message, 'data': data};

Map<String, dynamic> _plan({
  String id = 'p1',
  String name = 'November 2026 budget',
  String period = '2026-11',
  Object total = 50000.00,
  Object allocated = 30000.00,
  Object unallocated = 20000.00,
  int count = 6,
  bool archived = false,
  int? copied,
  int? skipped,
}) =>
    <String, dynamic>{
      'id': id,
      'groupId': 'g1',
      'name': name,
      'currency': 'INR',
      'periodType': 'MONTHLY',
      'period': period,
      'year': int.parse(period.substring(0, 4)),
      'month': int.parse(period.substring(5)),
      'startDate': '$period-01',
      'endDate': '$period-30',
      'totalAmount': total,
      'allocatedAmount': allocated,
      'unallocatedAmount': unallocated,
      'allocationCount': count,
      'archived': archived,
      if (copied != null) 'copiedAllocations': copied,
      if (skipped != null) 'skippedAllocations': skipped,
    };

Map<String, dynamic> _alloc({
  String cat = 'c1',
  Object amount = 8000.00,
  int pct = 80,
  String? parent,
  String name = 'Groceries',
}) =>
    <String, dynamic>{
      'id': 'a-$cat',
      'planId': 'p1',
      'categoryId': cat,
      'parentCategoryId': parent,
      'categoryName': name,
      'categoryIcon': 'shopping_cart',
      'categoryColor': '#10B981',
      'categoryArchived': false,
      'categoryHidden': false,
      'amount': amount,
      'alertThresholdPct': pct,
    };

Map<String, dynamic> _allocList(List<Map<String, dynamic>> rows) =>
    <String, dynamic>{
      'planId': 'p1',
      'totalAmount': 50000.00,
      'allocatedAmount': 30000.00,
      'unallocatedAmount': 20000.00,
      'allocations': rows,
    };

Map<String, dynamic> _summary({Object? percent = 33.00}) => <String, dynamic>{
      'plan': _plan(total: 10000.00, allocated: 3800.00, unallocated: 6200.00),
      'totalAmount': 10000.00,
      'allocatedAmount': 3800.00,
      'unallocatedAmount': 6200.00,
      'spentAmount': 3300.00,
      'remainingAmount': 6700.00,
      'percentUsed': percent,
      'status': 'OK',
      'spentOutsideAllocations': 350.00,
      'categories': <Map<String, dynamic>>[
        <String, dynamic>{
          'allocationId': 'al1',
          'categoryId': 'c1',
          'parentCategoryId': null,
          'categoryName': 'Groceries',
          'categoryIcon': 'shopping_cart',
          'categoryColor': '#10B981',
          'allocatedAmount': 1000.00,
          'spentAmount': 799.99,
          'remainingAmount': 200.01,
          'percentUsed': 80.00,
          'alertThresholdPct': 80,
          'status': 'NEARING',
        },
      ],
    };

({HttpPlansRepository repo, FakeAdapter adapter}) _make(FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = adapter;
  return (repo: HttpPlansRepository(dio), adapter: adapter);
}

Future<ResponseBody> _fail(int status, String message) async =>
    ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'success': false,
        'message': message,
        'data': null,
      }),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );

const _g = 'g1';
const _nov = PlanMonth(2026, 11);

void main() {
  group('list', () {
    test('GET with month and includeArchived, parses every plan field',
        () async {
      final t = _make((o) async => jsonBody(
          _env(<Object>[
            _plan(copied: null),
            _plan(id: 'p0', period: '2026-10', archived: true, count: 0),
          ]),
          200));
      final plans = await t.repo.list(_g, month: _nov, includeArchived: true);
      final r = t.adapter.requests.single;
      expect(r.method, 'GET');
      expect(r.path, '/api/v1/groups/g1/plans');
      expect(r.queryParameters,
          <String, dynamic>{'month': '2026-11', 'includeArchived': true});
      expect(plans, hasLength(2));
      final p = plans.first;
      expect(p.id, 'p1');
      expect(p.month, _nov);
      expect(p.totalPaise, 5000000);
      expect(p.allocatedPaise, 3000000);
      expect(p.unallocatedPaise, 2000000);
      expect(p.allocationCount, 6);
      expect(p.archived, isFalse);
      expect(p.copiedAllocations, isNull);
      expect(plans.last.archived, isTrue);
    });

    test('without a month: only includeArchived=false is sent', () async {
      final t = _make((o) async => jsonBody(_env(<Object>[]), 200));
      expect(await t.repo.list(_g), isEmpty);
      expect(t.adapter.requests.single.queryParameters,
          <String, dynamic>{'includeArchived': false});
    });

    test('a non-array body is a format error', () async {
      final t = _make((o) async => jsonBody(_env(<String, dynamic>{}), 200));
      await expectLater(t.repo.list(_g), throwsA(isA<ApiFormatException>()));
    });
  });

  group('create', () {
    test('POST year, month, total as a decimal number and name', () async {
      final t = _make((o) async => jsonBody(_env(_plan()), 201));
      final p = await t.repo.create(_g,
          month: _nov, totalPaise: 5000050, name: 'Diwali month');
      final r = t.adapter.requests.single;
      expect(r.method, 'POST');
      expect(r.path, '/api/v1/groups/g1/plans');
      expect(r.data, <String, dynamic>{
        'year': 2026,
        'month': 11,
        'totalAmount': 50000.5,
        'name': 'Diwali month',
      });
      expect(p.id, 'p1');
    });

    test('whole rupees go out as integers, optional fields are omitted',
        () async {
      final t = _make((o) async => jsonBody(_env(_plan()), 201));
      await t.repo.create(_g, month: _nov, totalPaise: 5000000);
      expect(t.adapter.requests.single.data,
          <String, dynamic>{'year': 2026, 'month': 11, 'totalAmount': 50000});
      await t.repo.create(_g, month: _nov);
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'year': 2026, 'month': 11});
    });

    test('copyFromPrevious is sent and the copy counts are parsed', () async {
      final t = _make(
          (o) async => jsonBody(_env(_plan(copied: 5, skipped: 1)), 201));
      final p = await t.repo.create(_g, month: _nov, copyFromPrevious: true);
      expect(t.adapter.requests.single.data['copyFromPrevious'], isTrue);
      expect(p.copiedAllocations, 5);
      expect(p.skippedAllocations, 1);
    });
  });

  group('get, update, archive, restore, delete', () {
    test('GET one plan', () async {
      final t = _make((o) async => jsonBody(_env(_plan()), 200));
      final p = await t.repo.get(_g, 'p1');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/plans/p1');
      expect(p.name, 'November 2026 budget');
    });

    test('PATCH sends only the given fields', () async {
      final t = _make((o) async => jsonBody(_env(_plan()), 200));
      await t.repo.update(_g, 'p1', name: 'New');
      expect(t.adapter.requests.last.method, 'PATCH');
      expect(t.adapter.requests.last.data, <String, dynamic>{'name': 'New'});
      await t.repo.update(_g, 'p1', totalPaise: 123456);
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'totalAmount': 1234.56});
    });

    test('archive and restore POST to the action path', () async {
      final t = _make(
          (o) async => jsonBody(_env(_plan(archived: true)), 200));
      final p = await t.repo.archive(_g, 'p1');
      expect(t.adapter.requests.last.method, 'POST');
      expect(
          t.adapter.requests.last.path, '/api/v1/groups/g1/plans/p1/archive');
      expect(p.archived, isTrue);
      await t.repo.restore(_g, 'p1');
      expect(
          t.adapter.requests.last.path, '/api/v1/groups/g1/plans/p1/restore');
    });

    test('DELETE', () async {
      final t = _make((o) async => jsonBody(_env(null), 200));
      await t.repo.delete(_g, 'p1');
      expect(t.adapter.requests.single.method, 'DELETE');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/plans/p1');
    });
  });

  group('allocations', () {
    test('GET list with the envelope and effective names', () async {
      final t = _make((o) async => jsonBody(
          _env(_allocList(<Map<String, dynamic>>[
            _alloc(),
            _alloc(cat: 'c2', parent: 'c1', name: 'Milk & dairy', pct: 75),
          ])),
          200));
      final l = await t.repo.allocations(_g, 'p1');
      expect(t.adapter.requests.single.path,
          '/api/v1/groups/g1/plans/p1/allocations');
      expect(l.totalPaise, 5000000);
      expect(l.unallocatedPaise, 2000000);
      expect(l.allocations.first.amountPaise, 800000);
      expect(l.allocations.first.categoryName, 'Groceries');
      expect(l.allocations.last.parentCategoryId, 'c1');
      expect(l.allocations.last.alertThresholdPct, 75);
    });

    test('bulk PUT sends the full list and totalAmount; null threshold is omitted',
        () async {
      final t = _make((o) async => jsonBody(
          _env(_allocList(<Map<String, dynamic>>[_alloc()])), 200));
      final l = await t.repo.replaceAllocations(
        _g,
        'p1',
        const <AllocationDraft>[
          AllocationDraft(categoryId: 'c1', amountPaise: 79999),
          AllocationDraft(
              categoryId: 'c2', amountPaise: 1000000, alertThresholdPct: 90),
        ],
        totalPaise: 6000000,
      );
      final r = t.adapter.requests.single;
      expect(r.method, 'PUT');
      expect(r.path, '/api/v1/groups/g1/plans/p1/allocations');
      expect(r.data, <String, dynamic>{
        'allocations': <Map<String, dynamic>>[
          <String, dynamic>{'categoryId': 'c1', 'amount': 799.99},
          <String, dynamic>{
            'categoryId': 'c2',
            'amount': 10000,
            'alertThresholdPct': 90,
          },
        ],
        'totalAmount': 60000,
      });
      expect(l.allocations, hasLength(1));
    });

    test('an empty list clears all and no total leaves the total alone',
        () async {
      final t = _make((o) async =>
          jsonBody(_env(_allocList(<Map<String, dynamic>>[])), 200));
      await t.repo.replaceAllocations(_g, 'p1', const <AllocationDraft>[]);
      expect(t.adapter.requests.single.data,
          <String, dynamic>{'allocations': <Object>[]});
    });

    test('single upsert PUT by category (201 first time, 200 afterwards)',
        () async {
      var n = 0;
      final t = _make((o) async => jsonBody(_env(_alloc()), n++ == 0 ? 201 : 200));
      final a = await t.repo
          .upsertAllocation(_g, 'p1', 'c1', amountPaise: 800000, thresholdPct: 75);
      final r = t.adapter.requests.single;
      expect(r.method, 'PUT');
      expect(r.path, '/api/v1/groups/g1/plans/p1/allocations/c1');
      expect(r.data, <String, dynamic>{'amount': 8000, 'alertThresholdPct': 75});
      expect(a.categoryId, 'c1');
      await t.repo.upsertAllocation(_g, 'p1', 'c1', amountPaise: 800000);
      expect(t.adapter.requests.last.data, <String, dynamic>{'amount': 8000});
    });

    test('threshold PATCH and allocation DELETE', () async {
      final t = _make((o) async => jsonBody(_env(_alloc(pct: 90)), 200));
      final a = await t.repo.setThreshold(_g, 'p1', 'c1', 90);
      expect(t.adapter.requests.last.method, 'PATCH');
      expect(t.adapter.requests.last.path,
          '/api/v1/groups/g1/plans/p1/allocations/c1');
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'alertThresholdPct': 90});
      expect(a.alertThresholdPct, 90);
      await t.repo.deleteAllocation(_g, 'p1', 'c1');
      expect(t.adapter.requests.last.method, 'DELETE');
    });
  });

  group('summary and current', () {
    test('summary parses totals, rows, exact paise and nullable percent',
        () async {
      final t = _make((o) async => jsonBody(_env(_summary()), 200));
      final s = await t.repo.summary(_g, 'p1');
      expect(t.adapter.requests.single.path,
          '/api/v1/groups/g1/plans/p1/summary');
      expect(s.totalPaise, 1000000);
      expect(s.allocatedPaise, 380000);
      expect(s.unallocatedPaise, 620000);
      expect(s.spentPaise, 330000);
      expect(s.remainingPaise, 670000);
      expect(s.percentUsed, 33.0);
      expect(s.status, BudgetStatus.ok);
      expect(s.spentOutsideAllocationsPaise, 35000);
      expect(s.allocatedPercent, 38);
      expect(s.spentPercent, 33);
      final c = s.categories.single;
      expect(c.spentPaise, 79999);
      expect(c.remainingPaise, 20001);
      expect(c.percentUsed, 80.0);
      expect(c.status, BudgetStatus.nearing);
      expect(c.alertThresholdPct, 80);
    });

    test('percentUsed null (total 0) stays null and the spent percent too',
        () async {
      final body = _summary(percent: null);
      body['totalAmount'] = 0;
      final t = _make((o) async => jsonBody(_env(body), 200));
      final s = await t.repo.summary(_g, 'p1');
      expect(s.percentUsed, isNull);
      expect(s.spentPercent, isNull);
      expect(s.allocatedPercent, 0);
    });

    test('current sends the month and parses the summary', () async {
      final t = _make((o) async => jsonBody(_env(_summary()), 200));
      final s = await t.repo.current(_g, month: _nov);
      final r = t.adapter.requests.single;
      expect(r.path, '/api/v1/groups/g1/plans/current');
      expect(r.queryParameters, <String, dynamic>{'month': '2026-11'});
      expect(s.plan.id, 'p1');
    });

    test('current without a month sends no parameter', () async {
      final t = _make((o) async => jsonBody(_env(_summary()), 200));
      await t.repo.current(_g);
      expect(t.adapter.requests.single.queryParameters, isEmpty);
    });

    test('an unknown status is a format error', () async {
      final body = _summary()..['status'] = 'WEIRD';
      final t = _make((o) async => jsonBody(_env(body), 200));
      await expectLater(
          t.repo.summary(_g, 'p1'), throwsA(isA<ApiFormatException>()));
    });
  });

  group('error mapping', () {
    Future<Object> call(int status, String message) async {
      final t = _make((o) => _fail(status, message));
      try {
        await t.repo.get(_g, 'p1');
      } catch (e) {
        return e;
      }
      throw StateError('did not throw');
    }

    test('400 keeps the server message', () async {
      final e = await call(400, 'month must look like YYYY-MM (for example 2026-11)');
      expect(e, isA<PlanValidationFailure>());
      expect((e as PlanFailure).message,
          'month must look like YYYY-MM (for example 2026-11)');
    });

    test('403 viewer', () async {
      final e = await call(403, 'You do not have permission to do this');
      expect(e, isA<PlanForbiddenFailure>());
    });

    test('404 kinds are told apart by the message', () async {
      var e = await call(404, 'Group not found') as PlanNotFoundFailure;
      expect(e.isGroupMissing, isTrue);
      expect(e.isNoPlanForMonth, isFalse);
      e = await call(404, 'Plan not found') as PlanNotFoundFailure;
      expect(e.isPlanMissing, isTrue);
      expect(e.isGroupMissing, isFalse);
      e = await call(404, 'No plan for this month') as PlanNotFoundFailure;
      expect(e.isNoPlanForMonth, isTrue);
      expect(e.isPlanMissing, isFalse);
      e = await call(404, 'There is no plan for the previous month to copy from')
          as PlanNotFoundFailure;
      expect(e.isNoPreviousPlan, isTrue);
      e = await call(404, 'Category not found') as PlanNotFoundFailure;
      expect(e.isCategoryMissing, isTrue);
    });

    test('409 keeps the server message verbatim', () async {
      const msg =
          'The allocations (INR 60000.00) would be more than the plan total (INR 50000.00). Raise the total or lower an allocation';
      final e = await call(409, msg);
      expect(e, isA<PlanConflictFailure>());
      expect((e as PlanFailure).message, msg);
      expect(e.toString(), msg);
    });

    test('409 for the other documented cases', () async {
      for (final msg in <String>[
        'This group already has a plan for this month. Archive it first',
        "'Groceries' and its sub-category 'Milk & dairy' cannot both have an allocation in the same plan. Keep only one of them",
        'This plan has transactions and cannot be deleted. Archive it instead',
        'The plan total (INR 100.00) cannot be less than what is already allocated (INR 200.00). Lower the allocations first',
      ]) {
        final e = await call(409, msg);
        expect(e, isA<PlanConflictFailure>());
        expect((e as PlanFailure).message, msg);
      }
    });

    test('401, 500 and a network error', () async {
      expect(await call(401, 'nope'), isA<PlanUnauthenticatedFailure>());
      expect(await call(500, 'boom'), isA<PlanUnavailableFailure>());
      final t = _make((o) async => throw DioException(
          requestOptions: o, type: DioExceptionType.connectionError));
      await expectLater(
          t.repo.list(_g), throwsA(isA<PlanUnavailableFailure>()));
    });

    test('every write maps errors too', () async {
      final t = _make((o) => _fail(403, 'You do not have permission'));
      await expectLater(t.repo.create(_g, month: _nov),
          throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(t.repo.update(_g, 'p1', name: 'x'),
          throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(
          t.repo.archive(_g, 'p1'), throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(
          t.repo.restore(_g, 'p1'), throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(
          t.repo.delete(_g, 'p1'), throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(
          t.repo.replaceAllocations(_g, 'p1', const <AllocationDraft>[]),
          throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(
          t.repo.upsertAllocation(_g, 'p1', 'c', amountPaise: 100),
          throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(t.repo.setThreshold(_g, 'p1', 'c', 80),
          throwsA(isA<PlanForbiddenFailure>()));
      await expectLater(t.repo.deleteAllocation(_g, 'p1', 'c'),
          throwsA(isA<PlanForbiddenFailure>()));
    });
  });

  group('malformed bodies', () {
    test('missing money field is a format error', () async {
      final bad = _plan()..remove('totalAmount');
      final t = _make((o) async => jsonBody(_env(bad), 200));
      await expectLater(
          t.repo.get(_g, 'p1'), throwsA(isA<ApiFormatException>()));
    });

    test('money as a decimal string is accepted', () async {
      final t = _make((o) async => jsonBody(
          _env(_plan(total: '1500.10', allocated: '0.05', unallocated: '1500.05')),
          200));
      final p = await t.repo.get(_g, 'p1');
      expect(p.totalPaise, 150010);
      expect(p.allocatedPaise, 5);
    });
  });
}
