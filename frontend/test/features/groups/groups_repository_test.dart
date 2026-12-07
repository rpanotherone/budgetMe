import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _env(Object? data, {String message = 'OK'}) =>
    <String, dynamic>{'success': true, 'message': message, 'data': data};

Map<String, dynamic> _group({
  String id = 'g1',
  String name = 'Sharma family',
  String type = 'FAMILY',
  String role = 'ADMIN',
  int count = 3,
  String? code,
  bool settings = false,
}) =>
    <String, dynamic>{
      'id': id,
      'name': name,
      'type': type,
      'myRole': role,
      'memberCount': count,
      'ownerId': 'u1',
      if (code != null) 'inviteCode': code,
      if (settings) 'settings': <String, dynamic>{'currency': 'INR'},
    };

Map<String, dynamic> _member({
  String id = 'u2',
  String name = 'Priya',
  String role = 'EDITOR',
  String? email,
}) =>
    <String, dynamic>{
      'userId': id,
      'displayName': name,
      'role': role,
      'joinedAt': '2026-11-01T10:00:00Z',
      if (email != null) 'email': email,
    };

({HttpGroupsRepository repo, FakeAdapter adapter}) _make(FakeHandler handler) {
  final adapter = FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = adapter;
  return (repo: HttpGroupsRepository(dio), adapter: adapter);
}

Future<ResponseBody> _fail(int status, String message,
        {Map<String, List<String>>? headers}) async =>
    ResponseBody.fromString(
      '{"success":false,"message":"$message","data":null}',
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        ...?headers,
      },
    );

void main() {
  group('endpoints', () {
    test('list: GET /groups parses summaries (no invite code)', () async {
      final t = _make((o) async => jsonBody(
          _env(<Object>[
            _group(id: 'p', name: 'Personal', type: 'PERSONAL', count: 1),
            _group(role: 'viewer', type: 'business'),
          ]),
          200));
      final list = await t.repo.list();
      expect(t.adapter.requests.single.method, 'GET');
      expect(t.adapter.requests.single.path, '/api/v1/groups');
      expect(list, hasLength(2));
      expect(list[0].isPersonal, isTrue);
      expect(list[0].memberCountLabel, '1 member');
      expect(list[1].myRole, GroupRole.viewer, reason: 'case-insensitive');
      expect(list[1].type, GroupType.business);
      expect(list[1].inviteCode, isNull);
    });

    test('create: POST /groups with name and API type value', () async {
      final t = _make((o) async => jsonBody(_env(_group(code: 'ABC')), 201));
      final g = await t.repo.create(name: 'Home', type: GroupType.family);
      final r = t.adapter.requests.single;
      expect(r.method, 'POST');
      expect(r.path, '/api/v1/groups');
      expect(r.data, <String, dynamic>{'name': 'Home', 'type': 'FAMILY'});
      expect(g.inviteCode, 'ABC');
      expect(g.canSeeInvite, isTrue);
    });

    test('get: GET /groups/{id} with invite code and settings', () async {
      final t = _make((o) async =>
          jsonBody(_env(_group(code: 'K7M2QX9WH4TB', settings: true)), 200));
      final g = await t.repo.get('g1');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1');
      expect(g.inviteCode, 'K7M2QX9WH4TB');
      expect(g.settings, <String, dynamic>{'currency': 'INR'});
    });

    test('rename: PATCH /groups/{id} with only the name', () async {
      final t = _make((o) async => jsonBody(_env(_group(name: 'New')), 200));
      final g = await t.repo.rename('g1', 'New');
      final r = t.adapter.requests.single;
      expect(r.method, 'PATCH');
      expect(r.path, '/api/v1/groups/g1');
      expect(r.data, <String, dynamic>{'name': 'New'});
      expect(g.name, 'New');
    });

    test('delete: DELETE /groups/{id}', () async {
      final t = _make((o) async => jsonBody(_env(null), 200));
      await t.repo.delete('g1');
      expect(t.adapter.requests.single.method, 'DELETE');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1');
    });

    test('join: 201 = joined, 200 = already a member', () async {
      var status = 201;
      final t =
          _make((o) async => jsonBody(_env(_group(role: 'VIEWER')), status));
      final first = await t.repo.join('K7M2QX9WH4TB');
      expect(first.alreadyMember, isFalse);
      expect(first.group.myRole, GroupRole.viewer);
      status = 200;
      final again = await t.repo.join('K7M2QX9WH4TB');
      expect(again.alreadyMember, isTrue);
      final r = t.adapter.requests.first;
      expect(r.method, 'POST');
      expect(r.path, '/api/v1/groups/join');
      expect(r.data, <String, dynamic>{'inviteCode': 'K7M2QX9WH4TB'});
    });

    test('rotateInvite: POST /groups/{id}/invite/rotate', () async {
      final t = _make((o) async => jsonBody(
          _env(<String, dynamic>{
            'inviteCode': 'NEWCODE23456',
            'rotatedAt': '2026-11-28T09:00:00Z',
          }),
          200));
      final r = await t.repo.rotateInvite('g1');
      expect(t.adapter.requests.single.method, 'POST');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/invite/rotate');
      expect(r.inviteCode, 'NEWCODE23456');
      expect(r.rotatedAt, DateTime.utc(2026, 11, 28, 9));
    });

    test('members: GET /groups/{id}/members, email only for admins', () async {
      final t = _make((o) async => jsonBody(
          _env(<Object>[
            _member(id: 'u1', name: 'Ada', role: 'ADMIN', email: 'a@x.in'),
            _member(),
          ]),
          200));
      final list = await t.repo.members('g1');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/members');
      expect(list[0].email, 'a@x.in');
      expect(list[1].email, isNull);
      expect(list[1].role, GroupRole.editor);
      expect(list[1].joinedAt, DateTime.utc(2026, 11, 1, 10));
    });

    test('changeRole: PATCH /groups/{id}/members/{userId} with the role',
        () async {
      final t = _make(
          (o) async => jsonBody(_env(_member(id: 'u2', role: 'VIEWER')), 200));
      final m = await t.repo.changeRole('g1', 'u2', GroupRole.viewer);
      final r = t.adapter.requests.single;
      expect(r.method, 'PATCH');
      expect(r.path, '/api/v1/groups/g1/members/u2');
      expect(r.data, <String, dynamic>{'role': 'VIEWER'});
      expect(m.role, GroupRole.viewer);
    });

    test('removeMember: DELETE /groups/{id}/members/{userId}', () async {
      final t = _make((o) async => jsonBody(_env(null), 200));
      await t.repo.removeMember('g1', 'u2');
      expect(t.adapter.requests.single.method, 'DELETE');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/members/u2');
    });

    test('leave: POST /groups/{id}/leave', () async {
      final t = _make((o) async => jsonBody(_env(null), 200));
      await t.repo.leave('g1');
      expect(t.adapter.requests.single.method, 'POST');
      expect(t.adapter.requests.single.path, '/api/v1/groups/g1/leave');
    });
  });

  group('error mapping', () {
    Future<Object> thrown(int status, String message,
        {Map<String, List<String>>? headers}) async {
      final t = _make((o) => _fail(status, message, headers: headers));
      try {
        await t.repo.get('g1');
      } catch (e) {
        return e;
      }
      fail('expected a failure');
    }

    test('400 -> validation with the server message', () async {
      final e = await thrown(400, 'name must not be blank');
      expect(e, isA<GroupValidationFailure>());
      expect((e as GroupFailure).message, 'name must not be blank');
    });

    test('401 -> unauthenticated', () async {
      expect(await thrown(401, 'Authentication required'),
          isA<GroupUnauthenticatedFailure>());
    });

    test('403 -> forbidden with the server message', () async {
      final e = await thrown(
          403, 'You do not have permission to do this in this group');
      expect(e, isA<GroupForbiddenFailure>());
      expect((e as GroupFailure).message,
          'You do not have permission to do this in this group');
    });

    test('404 -> not found', () async {
      final e = await thrown(404, 'Group not found');
      expect(e, isA<GroupNotFoundFailure>());
      expect((e as GroupFailure).message, 'Group not found');
    });

    test('409 -> conflict keeps the server message verbatim', () async {
      const msg =
          'A group must keep at least one admin. Make another member an admin first, or delete the group.';
      final e = await thrown(409, msg);
      expect(e, isA<GroupConflictFailure>());
      expect(e.toString(), msg);
    });

    test('429 -> rate limited with the Retry-After seconds', () async {
      final e = await thrown(
          429, 'Too many attempts to join a group. Try again later.',
          headers: <String, List<String>>{
            'retry-after': <String>['891'],
          });
      expect(e, isA<GroupRateLimitedFailure>());
      expect((e as GroupRateLimitedFailure).retryAfterSeconds, 891);
      expect(e.message, 'Too many attempts to join a group. Try again later.');
    });

    test('429 without Retry-After -> null seconds', () async {
      final e = await thrown(429, 'Slow down');
      expect((e as GroupRateLimitedFailure).retryAfterSeconds, isNull);
    });

    test('503 and connection errors -> unavailable with a friendly message',
        () async {
      final e = await thrown(503, 'Service unavailable');
      expect(e, isA<GroupUnavailableFailure>());
      final t = _make((o) async => throw DioException.connectionError(
          requestOptions: o, reason: 'offline'));
      await expectLater(
          t.repo.list(),
          throwsA(isA<GroupUnavailableFailure>().having(
              (f) => f.message, 'message', contains('Could not connect'))));
    });

    test('every method maps errors (409, 403, 404 on the matching calls)',
        () async {
      final conflict = _make((o) => _fail(409, 'last admin'));
      await expectLater(
          conflict.repo.leave('g1'), throwsA(isA<GroupConflictFailure>()));
      await expectLater(conflict.repo.removeMember('g1', 'u'),
          throwsA(isA<GroupConflictFailure>()));
      await expectLater(conflict.repo.changeRole('g1', 'u', GroupRole.viewer),
          throwsA(isA<GroupConflictFailure>()));
      await expectLater(
          conflict.repo.delete('g1'), throwsA(isA<GroupConflictFailure>()));
      await expectLater(conflict.repo.rotateInvite('g1'),
          throwsA(isA<GroupConflictFailure>()));
      final forbidden = _make((o) => _fail(403, 'no'));
      await expectLater(forbidden.repo.rename('g1', 'x'),
          throwsA(isA<GroupForbiddenFailure>()));
      final missing = _make((o) => _fail(404, 'Invite code is invalid'));
      await expectLater(
          missing.repo.join('ZZZ'), throwsA(isA<GroupNotFoundFailure>()));
      await expectLater(
          missing.repo.members('g1'), throwsA(isA<GroupNotFoundFailure>()));
      await expectLater(missing.repo.create(name: 'a', type: GroupType.family),
          throwsA(isA<GroupNotFoundFailure>()));
      await expectLater(
          missing.repo.list(), throwsA(isA<GroupNotFoundFailure>()));
    });
  });

  group('response shape', () {
    test('a malformed body becomes ApiFormatException, not a crash', () async {
      final t =
          _make((o) async => jsonBody(_env(<String, dynamic>{'id': 1}), 200));
      await expectLater(t.repo.get('g1'), throwsA(isA<ApiFormatException>()));
      final u = _make((o) async => jsonBody(_env('nope'), 200));
      await expectLater(u.repo.list(), throwsA(isA<ApiFormatException>()));
    });

    test('an unknown role or type is rejected', () async {
      final t = _make((o) async => jsonBody(_env(_group(role: 'OWNER')), 200));
      await expectLater(t.repo.get('g1'), throwsA(isA<ApiFormatException>()));
      final u = _make((o) async => jsonBody(_env(_group(type: 'CLUB')), 200));
      await expectLater(u.repo.get('g1'), throwsA(isA<ApiFormatException>()));
    });
  });

  group('role rules on the model', () {
    Group g(GroupType t, GroupRole r, {String? code}) => Group(
        id: 'g',
        name: 'n',
        type: t,
        myRole: r,
        memberCount: 2,
        inviteCode: code);

    test('admin of a shared group can do everything', () {
      final x = g(GroupType.family, GroupRole.admin, code: 'C');
      expect([
        x.canRename,
        x.canLeave,
        x.canDelete,
        x.canManageMembers,
        x.canSeeInvite
      ], everyElement(isTrue));
    });

    test('editor and viewer can only leave', () {
      for (final r in <GroupRole>[GroupRole.editor, GroupRole.viewer]) {
        final x = g(GroupType.business, r);
        expect(x.canLeave, isTrue);
        expect([x.canRename, x.canDelete, x.canManageMembers, x.canSeeInvite],
            everyElement(isFalse));
      }
    });

    test('personal group: rename only', () {
      final x = g(GroupType.personal, GroupRole.admin);
      expect(x.canRename, isTrue);
      expect([x.canLeave, x.canDelete, x.canManageMembers, x.canSeeInvite],
          everyElement(isFalse));
    });
  });
}
