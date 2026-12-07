import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';

/// In-memory [GroupsRepository] that follows the server rules in docs/groups/GROUPS_API.md (roles, last-admin 409,
/// personal group restrictions, idempotent join, same 404 for outsiders). It is the test double for widget tests
/// and never used by the running app.
class MockGroupsRepository implements GroupsRepository {
  MockGroupsRepository({
    List<Group>? groups,
    Map<String, List<GroupMember>>? members,
    this.me = mockMe,
    this.joinCodes = const <String, String>{},
    this.failure,
  })  : _groups = List<Group>.of(groups ?? mockGroups()),
        _members = <String, List<GroupMember>>{
          for (final e in (members ?? mockMembers()).entries)
            e.key: List<GroupMember>.of(e.value),
        };

  /// A repository whose every call throws [failure].
  MockGroupsRepository.failing(GroupFailure this.failure)
      : me = mockMe,
        joinCodes = const <String, String>{},
        _groups = <Group>[],
        _members = <String, List<GroupMember>>{};

  /// The signed-in user's id (matches the member rows).
  final String me;

  /// Valid invite codes (upper case) -> group id.
  final Map<String, String> joinCodes;

  /// When set, every call throws it.
  GroupFailure? failure;

  final List<Group> _groups;
  final Map<String, List<GroupMember>> _members;

  /// Calls received, e.g. `rotate:g-family`; for assertions.
  final List<String> calls = <String>[];
  int _seq = 0;

  void _enter(String call) {
    calls.add(call);
    final f = failure;
    if (f != null) throw f;
  }

  Group _find(String id) {
    final i = _groups.indexWhere((g) => g.id == id);
    if (i < 0) throw const GroupNotFoundFailure('Group not found');
    return _groups[i];
  }

  void _replace(Group g) =>
      _groups[_groups.indexWhere((x) => x.id == g.id)] = g;

  void _requireAdmin(Group g) {
    if (!g.iAmAdmin) {
      throw const GroupForbiddenFailure(
          'You do not have permission to do this in this group');
    }
  }

  static const String lastAdminMessage =
      'A group must keep at least one admin. Make another member an admin first, or delete the group.';
  static const String personalMessage =
      'This is your personal group. It cannot be changed this way.';

  int _adminCount(String id) => (_members[id] ?? const <GroupMember>[])
      .where((m) => m.role.isAdmin)
      .length;

  @override
  Future<List<Group>> list() async {
    _enter('list');
    final sorted = List<Group>.of(_groups)
      ..sort((a, b) {
        final t = a.type.index.compareTo(b.type.index);
        return t != 0 ? t : a.name.compareTo(b.name);
      });
    return sorted
        .map((g) => Group(
              id: g.id,
              name: g.name,
              type: g.type,
              myRole: g.myRole,
              memberCount: g.memberCount,
              ownerId: g.ownerId,
            ))
        .toList();
  }

  @override
  Future<Group> create({required String name, required GroupType type}) async {
    _enter('create:$name:${type.apiValue}');
    if (type == GroupType.personal) {
      throw const GroupValidationFailure(
          'A personal group is created automatically and cannot be created manually');
    }
    final id = 'g-new-${++_seq}';
    final g = Group(
      id: id,
      name: name,
      type: type,
      myRole: GroupRole.admin,
      memberCount: 1,
      ownerId: me,
      inviteCode: 'NEW${_seq}CODE2345'.substring(0, 12),
    );
    _groups.add(g);
    _members[id] = <GroupMember>[
      GroupMember(userId: me, displayName: 'You', role: GroupRole.admin),
    ];
    return g;
  }

  @override
  Future<Group> get(String id) async {
    _enter('get:$id');
    return _find(id);
  }

  @override
  Future<Group> rename(String id, String name) async {
    _enter('rename:$id:$name');
    final g = _find(id);
    _requireAdmin(g);
    final next = g.copyWith(name: name);
    _replace(next);
    return next;
  }

  @override
  Future<void> delete(String id) async {
    _enter('delete:$id');
    final g = _find(id);
    _requireAdmin(g);
    if (g.isPersonal) throw const GroupConflictFailure(personalMessage);
    _groups.remove(g);
  }

  @override
  Future<JoinResult> join(String inviteCode) async {
    _enter('join:$inviteCode');
    final id = joinCodes[inviteCode.trim().toUpperCase()];
    if (id == null) {
      throw const GroupNotFoundFailure(
          'Invite code is invalid or no longer active');
    }
    final existing = _groups.where((g) => g.id == id);
    if (existing.isNotEmpty) {
      return JoinResult(group: existing.first, alreadyMember: true);
    }
    final g = Group(
      id: id,
      name: 'Joined group',
      type: GroupType.family,
      myRole: GroupRole.viewer,
      memberCount: 2,
    );
    _groups.add(g);
    return JoinResult(group: g, alreadyMember: false);
  }

  @override
  Future<InviteRotation> rotateInvite(String id) async {
    _enter('rotate:$id');
    final g = _find(id);
    _requireAdmin(g);
    if (g.isPersonal) throw const GroupConflictFailure(personalMessage);
    final code = 'ROT${++_seq}CODE2345XY'.substring(0, 12);
    _replace(Group(
      id: g.id,
      name: g.name,
      type: g.type,
      myRole: g.myRole,
      memberCount: g.memberCount,
      ownerId: g.ownerId,
      inviteCode: code,
    ));
    return InviteRotation(
        inviteCode: code, rotatedAt: DateTime.utc(2026, 11, 28));
  }

  @override
  Future<List<GroupMember>> members(String id) async {
    _enter('members:$id');
    final g = _find(id);
    return (_members[id] ?? const <GroupMember>[])
        .map((m) => g.iAmAdmin
            ? m
            : GroupMember(
                userId: m.userId,
                displayName: m.displayName,
                role: m.role,
                joinedAt: m.joinedAt,
              ))
        .toList();
  }

  @override
  Future<GroupMember> changeRole(
      String id, String userId, GroupRole role) async {
    _enter('role:$id:$userId:${role.apiValue}');
    final g = _find(id);
    _requireAdmin(g);
    if (g.isPersonal) throw const GroupConflictFailure(personalMessage);
    final list = _members[id]!;
    final i = list.indexWhere((m) => m.userId == userId);
    if (i < 0) throw const GroupNotFoundFailure('Member not found');
    final old = list[i];
    if (old.role.isAdmin && !role.isAdmin && _adminCount(id) <= 1) {
      throw const GroupConflictFailure(lastAdminMessage);
    }
    final next = GroupMember(
      userId: old.userId,
      displayName: old.displayName,
      role: role,
      joinedAt: old.joinedAt,
      email: old.email,
    );
    list[i] = next;
    if (userId == me) {
      _replace(Group(
        id: g.id,
        name: g.name,
        type: g.type,
        myRole: role,
        memberCount: g.memberCount,
        ownerId: g.ownerId,
        inviteCode: role.isAdmin ? g.inviteCode : null,
      ));
    }
    return next;
  }

  @override
  Future<void> removeMember(String id, String userId) async {
    _enter('remove:$id:$userId');
    final g = _find(id);
    if (userId != me) _requireAdmin(g);
    if (g.isPersonal) throw const GroupConflictFailure(personalMessage);
    final list = _members[id]!;
    final i = list.indexWhere((m) => m.userId == userId);
    if (i < 0) throw const GroupNotFoundFailure('Member not found');
    if (list[i].role.isAdmin && _adminCount(id) <= 1) {
      throw const GroupConflictFailure(lastAdminMessage);
    }
    list.removeAt(i);
    _replace(g.copyWith(memberCount: list.length));
    if (userId == me) _groups.removeWhere((x) => x.id == id);
  }

  @override
  Future<void> leave(String id) async {
    _enter('leave:$id');
    final g = _find(id);
    if (g.isPersonal) throw const GroupConflictFailure(personalMessage);
    await removeMember(id, me);
  }
}

const String mockMe = '1';

/// Four groups covering every role and type.
List<Group> mockGroups() => const <Group>[
      Group(
        id: 'g-personal',
        name: 'Personal',
        type: GroupType.personal,
        myRole: GroupRole.admin,
        memberCount: 1,
        ownerId: mockMe,
      ),
      Group(
        id: 'g-family',
        name: 'Sharma family',
        type: GroupType.family,
        myRole: GroupRole.admin,
        memberCount: 3,
        ownerId: mockMe,
        inviteCode: 'K7M2QX9WH4TB',
      ),
      Group(
        id: 'g-business',
        name: 'Acme Expenses',
        type: GroupType.business,
        myRole: GroupRole.editor,
        memberCount: 8,
        ownerId: 'u-boss',
      ),
      Group(
        id: 'g-flat',
        name: 'Flat 302',
        type: GroupType.family,
        myRole: GroupRole.viewer,
        memberCount: 3,
        ownerId: 'u-neha',
      ),
    ];

Map<String, List<GroupMember>> mockMembers() => <String, List<GroupMember>>{
      'g-personal': <GroupMember>[
        const GroupMember(
            userId: mockMe,
            displayName: 'Ada Lovelace',
            role: GroupRole.admin,
            email: 'ada@example.com'),
      ],
      'g-family': <GroupMember>[
        GroupMember(
            userId: mockMe,
            displayName: 'Ada Lovelace',
            role: GroupRole.admin,
            joinedAt: DateTime.utc(2026, 10, 1),
            email: 'ada@example.com'),
        GroupMember(
            userId: 'u-priya',
            displayName: 'Priya Sharma',
            role: GroupRole.editor,
            joinedAt: DateTime.utc(2026, 10, 3),
            email: 'priya@example.com'),
        GroupMember(
            userId: 'u-amit',
            displayName: 'Amit Kumar',
            role: GroupRole.viewer,
            joinedAt: DateTime.utc(2026, 11, 1),
            email: 'amit@example.com'),
      ],
      'g-business': <GroupMember>[
        GroupMember(
            userId: 'u-boss',
            displayName: 'Rohan Mehta',
            role: GroupRole.admin,
            joinedAt: DateTime.utc(2026, 9, 1)),
        GroupMember(
            userId: mockMe,
            displayName: 'Ada Lovelace',
            role: GroupRole.editor,
            joinedAt: DateTime.utc(2026, 9, 5)),
      ],
      'g-flat': <GroupMember>[
        GroupMember(
            userId: 'u-neha',
            displayName: 'Neha Rao',
            role: GroupRole.admin,
            joinedAt: DateTime.utc(2026, 8, 1)),
        GroupMember(
            userId: mockMe,
            displayName: 'Ada Lovelace',
            role: GroupRole.viewer,
            joinedAt: DateTime.utc(2026, 8, 2)),
      ],
    };
