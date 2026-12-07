import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _env(Object? data, {String message = 'OK'}) =>
    <String, dynamic>{'success': true, 'message': message, 'data': data};

Map<String, dynamic> _cat({
  String id = 'c1',
  String? parentId,
  String type = 'EXPENSE',
  String name = 'Groceries',
  String? defaultName = 'Groceries',
  String? icon = 'shopping_cart',
  String? color = '#10B981',
  bool isSystem = true,
  bool hidden = false,
  bool archived = false,
  bool overridden = false,
  int sortOrder = 20,
  int childCount = 0,
  List<Map<String, dynamic>>? children,
}) =>
    <String, dynamic>{
      'id': id,
      'parentId': parentId,
      'type': type,
      'name': name,
      'defaultName': defaultName,
      'icon': icon,
      'color': color,
      'isSystem': isSystem,
      'hidden': hidden,
      'archived': archived,
      'overridden': overridden,
      'sortOrder': sortOrder,
      'childCount': childCount,
      if (children != null) 'children': children,
    };

({HttpCategoriesRepository repo, FakeAdapter adapter}) _make(
    FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = adapter;
  return (repo: HttpCategoriesRepository(dio), adapter: adapter);
}

Future<ResponseBody> _fail(int status, String message) async =>
    ResponseBody.fromString(
      '{"success":false,"message":"$message","data":null}',
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );

const _g = 'g1';

void main() {
  group('list', () {
    final body = _env(<String, dynamic>{
      'counts': <String, dynamic>{'EXPENSE': 15, 'INCOME': 6},
      'categories': <Object>[
        _cat(
            id: 'p',
            name: 'Housing & rent',
            defaultName: 'Housing & rent',
            childCount: 1,
            children: <Map<String, dynamic>>[
              _cat(id: 'k', parentId: 'p', name: 'Rent', defaultName: 'Rent'),
            ]),
        _cat(
            id: 'x',
            name: 'Pets',
            defaultName: null,
            isSystem: false,
            icon: null,
            color: null),
      ],
    });

    test('GET with the three flags, parses counts, tree and nulls', () async {
      final t = _make((o) async => jsonBody(body, 200));
      final list = await t.repo
          .list(_g, type: CategoryType.expense, includeHidden: true);
      final r = t.adapter.requests.single;
      expect(r.method, 'GET');
      expect(r.path, '/api/v1/groups/g1/categories');
      expect(r.queryParameters, <String, dynamic>{
        'type': 'EXPENSE',
        'includeHidden': true,
        'includeArchived': false,
      });
      expect(list.countOf(CategoryType.expense), 15);
      expect(list.countOf(CategoryType.income), 6);
      expect(list.categories, hasLength(2));
      final p = list.categories.first;
      expect(p.isTopLevel, isTrue);
      expect(p.isSystem, isTrue);
      expect(p.children.single.parentId, 'p');
      expect(p.children.single.isTopLevel, isFalse);
      expect(p.childCount, 1);
      final pets = list.categories.last;
      expect(pets.isSystem, isFalse);
      expect(pets.defaultName, isNull);
      expect(pets.icon, isNull);
      expect(pets.color, isNull);
      expect(pets.children, isEmpty);
      expect(list.find('k')!.name, 'Rent');
      expect(list.parentNameOf(list.find('k')!), 'Housing & rent');
    });

    test('without type: no type parameter; both types', () async {
      final t = _make((o) async => jsonBody(body, 200));
      await t.repo.list(_g);
      expect(t.adapter.requests.single.queryParameters,
          <String, dynamic>{'includeHidden': false, 'includeArchived': false});
    });

    test('a missing counts object gives zero, not a crash', () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{'categories': <Object>[]}), 200));
      final list = await t.repo.list(_g);
      expect(list.countOf(CategoryType.expense), 0);
      expect(list.categories, isEmpty);
    });

    test('type is case-insensitive and renamed system categories are flagged',
        () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{
            'counts': <String, dynamic>{},
            'categories': <Object>[
              _cat(type: 'income', name: 'Food', overridden: true),
            ],
          }),
          200));
      final c = (await t.repo.list(_g)).categories.single;
      expect(c.type, CategoryType.income);
      expect(c.isRenamed, isTrue);
      expect(c.overridden, isTrue);
    });

    for (final bad in <Object>[
      'nope',
      <String, dynamic>{'data': <String, dynamic>{}},
      <String, dynamic>{
        'data': <String, dynamic>{'categories': 'x'}
      },
      <String, dynamic>{
        'data': <String, dynamic>{
          'categories': <Object>[
            <String, dynamic>{'id': 1}
          ]
        }
      },
      <String, dynamic>{
        'data': <String, dynamic>{
          'categories': <Object>[_cat(type: 'WEIRD')]
        }
      },
    ]) {
      test('malformed body $bad is an ApiFormatException', () async {
        final t = _make((o) async => jsonBody(bad, 200));
        await expectLater(t.repo.list(_g), throwsA(isA<ApiFormatException>()));
      });
    }
  });

  group('writes', () {
    test('create: POST body has only what was given', () async {
      final t = _make((o) async => jsonBody(
          _env(_cat(id: 'n', name: 'Pets', isSystem: false), message: 'x'),
          201));
      final c = await t.repo.create(_g,
          name: 'Pets',
          type: CategoryType.expense,
          parentId: 'p',
          icon: 'home',
          color: '#EF4444');
      final r = t.adapter.requests.single;
      expect(r.method, 'POST');
      expect(r.path, '/api/v1/groups/g1/categories');
      expect(r.data, <String, dynamic>{
        'name': 'Pets',
        'type': 'EXPENSE',
        'parentId': 'p',
        'icon': 'home',
        'color': '#EF4444',
      });
      expect(c.id, 'n');

      await t.repo.create(_g, name: 'Bonus', type: CategoryType.income);
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'name': 'Bonus', 'type': 'INCOME'});
    });

    test('update custom: PATCH name, icon, colour only when given', () async {
      final t = _make((o) async => jsonBody(_env(_cat(isSystem: false)), 200));
      await t.repo
          .update(_g, 'c1', name: 'New', icon: 'bolt', color: '#3B82F6');
      final r = t.adapter.requests.single;
      expect(r.method, 'PATCH');
      expect(r.path, '/api/v1/groups/g1/categories/c1');
      expect(r.data,
          <String, dynamic>{'name': 'New', 'icon': 'bolt', 'color': '#3B82F6'});
    });

    test('update system override: displayName; blank string clears', () async {
      final t = _make((o) async => jsonBody(_env(_cat()), 200));
      await t.repo.update(_g, 'c1', displayName: 'Food', icon: 'local_cafe');
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'displayName': 'Food', 'icon': 'local_cafe'});
      await t.repo.update(_g, 'c1', displayName: '', icon: '', color: '');
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'displayName': '', 'icon': '', 'color': ''});
    });

    test('update move: parentId and makeTopLevel', () async {
      final t = _make((o) async => jsonBody(_env(_cat(isSystem: false)), 200));
      await t.repo.update(_g, 'c1', parentId: 'p2');
      expect(t.adapter.requests.last.data, <String, dynamic>{'parentId': 'p2'});
      await t.repo.update(_g, 'c1', makeTopLevel: true);
      expect(t.adapter.requests.last.data,
          <String, dynamic>{'makeTopLevel': true});
    });

    for (final a in <(String, Future<Category> Function(CategoriesRepository))>[
      ('hide', (r) => r.hide(_g, 'c1')),
      ('unhide', (r) => r.unhide(_g, 'c1')),
      ('archive', (r) => r.archive(_g, 'c1')),
      ('restore', (r) => r.restore(_g, 'c1')),
    ]) {
      test('${a.$1}: POST /{id}/${a.$1}', () async {
        final t = _make((o) async =>
            jsonBody(_env(_cat(hidden: a.$1 == 'hide')), 200));
        final c = await a.$2(t.repo);
        final r = t.adapter.requests.single;
        expect(r.method, 'POST');
        expect(r.path, '/api/v1/groups/g1/categories/c1/${a.$1}');
        expect(c.id, 'c1');
      });
    }

    test('delete: DELETE, void success (null data is fine)', () async {
      final t = _make((o) async =>
          jsonBody(<String, dynamic>{'success': true, 'data': null}, 200));
      await t.repo.delete(_g, 'c1');
      final r = t.adapter.requests.single;
      expect(r.method, 'DELETE');
      expect(r.path, '/api/v1/groups/g1/categories/c1');
    });
  });

  group('error mapping', () {
    Future<Object> failure(int status, String message,
        [Future<Object?> Function(CategoriesRepository)? call]) async {
      final t = _make((o) => _fail(status, message));
      try {
        await (call ?? (r) => r.hide(_g, 'c1'))(t.repo);
      } catch (e) {
        return e;
      }
      fail('expected a failure');
    }

    test('400 keeps the server message', () async {
      final e = await failure(400, 'Name must be between 1 and 100 characters',
          (r) => r.create(_g, name: '', type: CategoryType.expense));
      expect(e, isA<CategoryValidationFailure>());
      expect((e as CategoryFailure).message,
          'Name must be between 1 and 100 characters');
      expect(e.toString(), e.message);
    });

    test('401 is unauthenticated', () async {
      expect(await failure(401, 'x'), isA<CategoryUnauthenticatedFailure>());
    });

    test('403 viewer', () async {
      final e = await failure(403, 'You do not have permission');
      expect(e, isA<CategoryForbiddenFailure>());
      expect((e as CategoryFailure).message, 'You do not have permission');
    });

    test('404: group missing vs category missing', () async {
      final g = await failure(404, 'Group not found');
      expect(g, isA<CategoryNotFoundFailure>());
      expect((g as CategoryNotFoundFailure).isGroupMissing, isTrue);
      final c = await failure(404, 'Category not found');
      expect((c as CategoryNotFoundFailure).isGroupMissing, isFalse);
      final p = await failure(404, 'Parent category not found');
      expect((p as CategoryNotFoundFailure).isGroupMissing, isFalse);
    });

    test('409 keeps the server message verbatim', () async {
      for (final m in <String>[
        "A category named 'Pets' already exists here",
        'Category is in use. Archive it instead',
        'Category has sub-categories. Archive or move them first',
      ]) {
        final e = await failure(409, m, (r) => r.delete(_g, 'c1'));
        expect(e, isA<CategoryConflictFailure>());
        expect((e as CategoryFailure).message, m);
      }
    });

    test('409 without a message gets a safe default', () async {
      final t = _make((o) async => ResponseBody.fromString('', 409));
      await expectLater(
          t.repo.hide(_g, 'c1'),
          throwsA(isA<CategoryConflictFailure>()
              .having((e) => e.message, 'message', contains('Refresh'))));
    });

    test('5xx and network errors are unavailable', () async {
      expect(await failure(500, 'boom'), isA<CategoryUnavailableFailure>());
      final t = _make((o) => throw DioException.connectionError(
          requestOptions: o, reason: 'offline'));
      await expectLater(
          t.repo.list(_g), throwsA(isA<CategoryUnavailableFailure>()));
    });

    test('every method maps errors', () async {
      for (final call in <Future<Object?> Function(CategoriesRepository)>[
        (r) => r.list(_g),
        (r) => r.create(_g, name: 'a', type: CategoryType.income),
        (r) => r.update(_g, 'c1', name: 'a'),
        (r) => r.archive(_g, 'c1'),
        (r) => r.restore(_g, 'c1'),
        (r) => r.unhide(_g, 'c1'),
        (r) => r.delete(_g, 'c1'),
      ]) {
        final e = await failure(403, 'no', call);
        expect(e, isA<CategoryForbiddenFailure>());
      }
    });
  });
}
