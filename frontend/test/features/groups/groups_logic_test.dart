import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('validateGroupName (mirrors the backend NameRules)', () {
    test('accepts normal names, trims, and non-Latin scripts', () {
      expect(validateGroupName('Sharma family'), isNull);
      expect(validateGroupName('  Home  '), isNull);
      expect(validateGroupName('शर्मा परिवार'), isNull);
      expect(validateGroupName('x' * 100), isNull);
    });

    test('rejects blank, overlong, control and invisible characters', () {
      expect(validateGroupName(null), 'Enter a group name.');
      expect(validateGroupName('   '), 'Enter a group name.');
      expect(validateGroupName('x' * 101),
          'Group name must be at most 100 characters.');
      expect(validateGroupName('a\u0000b'), contains('control or invisible'));
      expect(validateGroupName('a​b'), contains('control or invisible'));
    });

    test('100 four-byte characters (exactly 400 bytes) are still allowed', () {
      expect(validateGroupName('\u{1F600}' * 100), isNull);
    });
  });

  group('parseDataList', () {
    test('parses a list and rejects other shapes', () {
      final ok = parseDataList(<String, dynamic>{
        'data': <Object>[
          <String, dynamic>{'v': 1},
          <String, dynamic>{'v': 2},
        ]
      }, (j) => j['v'] as int);
      expect(ok, <int>[1, 2]);
      expect(() => parseDataList(<String, dynamic>{'data': null}, (j) => j),
          throwsA(isA<ApiFormatException>()));
      expect(() => parseDataList('x', (j) => j),
          throwsA(isA<ApiFormatException>()));
      expect(
          () => parseDataList(<String, dynamic>{
                'data': <Object>[1]
              }, (j) => j),
          throwsA(isA<ApiFormatException>()));
    });
  });

  group('MockGroupsRepository follows the server rules', () {
    test('personal group: cannot be left, deleted or rotated (409)', () async {
      final repo = MockGroupsRepository();
      await expectLater(
          repo.leave('g-personal'), throwsA(isA<GroupConflictFailure>()));
      await expectLater(
          repo.delete('g-personal'), throwsA(isA<GroupConflictFailure>()));
      await expectLater(repo.rotateInvite('g-personal'),
          throwsA(isA<GroupConflictFailure>()));
      expect((await repo.rename('g-personal', 'Mine')).name, 'Mine');
    });

    test('last admin cannot leave or be demoted; another admin can', () async {
      final repo = MockGroupsRepository();
      await expectLater(
          repo.leave('g-family'), throwsA(isA<GroupConflictFailure>()));
      await expectLater(repo.changeRole('g-family', mockMe, GroupRole.viewer),
          throwsA(isA<GroupConflictFailure>()));
      await repo.changeRole('g-family', 'u-priya', GroupRole.admin);
      await repo.leave('g-family');
      expect((await repo.list()).any((g) => g.id == 'g-family'), isFalse);
    });

    test('non-admins get 403 on admin actions, outsiders get 404', () async {
      final repo = MockGroupsRepository();
      await expectLater(repo.rename('g-business', 'x'),
          throwsA(isA<GroupForbiddenFailure>()));
      await expectLater(
          repo.rotateInvite('g-flat'), throwsA(isA<GroupForbiddenFailure>()));
      await expectLater(repo.get('nope'), throwsA(isA<GroupNotFoundFailure>()));
    });

    test('e-mails only for admins; list carries no invite code', () async {
      final repo = MockGroupsRepository();
      expect((await repo.members('g-family')).every((m) => m.email != null),
          isTrue);
      expect((await repo.members('g-business')).every((m) => m.email == null),
          isTrue);
      expect((await repo.list()).every((g) => g.inviteCode == null), isTrue);
    });

    test('join is idempotent and keeps the role', () async {
      final repo = MockGroupsRepository(
          joinCodes: const <String, String>{'ABC': 'g-family'});
      final again = await repo.join(' abc ');
      expect(again.alreadyMember, isTrue);
      expect(again.group.myRole, GroupRole.admin);
      await expectLater(repo.join('zzz'), throwsA(isA<GroupNotFoundFailure>()));
    });
  });
}
