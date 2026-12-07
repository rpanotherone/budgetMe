import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';

const String _notAvailable =
    'Groups are not available in the on-device version yet.';

/// Local-first groups: the profile owns exactly one PERSONAL group (id from `AppDatabase.groupId()`), and the owner
/// is its only member and ADMIN. Sharing, invites and members need the server and arrive with sync (module 13).
class LocalGroupsRepository implements GroupsRepository {
  const LocalGroupsRepository(this._session);

  final LocalSession _session;

  Future<Group> _personal() async => Group(
        id: await _session.database.groupId(),
        name: 'Personal',
        type: GroupType.personal,
        myRole: GroupRole.admin,
        memberCount: 1,
        ownerId: _session.identity.userId,
      );

  @override
  Future<List<Group>> list() async => <Group>[await _personal()];

  @override
  Future<Group> get(String id) async {
    final g = await _personal();
    if (g.id != id) throw const GroupNotFoundFailure('Group not found.');
    return g;
  }

  @override
  Future<List<GroupMember>> members(String id) async {
    final g = await get(id);
    return <GroupMember>[
      GroupMember(
        userId: _session.identity.userId,
        displayName: _session.identity.userName,
        role: GroupRole.admin,
      ),
    ].where((_) => g.id == id).toList();
  }

  @override
  Future<Group> create({required String name, required GroupType type}) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<Group> rename(String id, String name) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<void> delete(String id) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<JoinResult> join(String inviteCode) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<InviteRotation> rotateInvite(String id) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<GroupMember> changeRole(String id, String userId, GroupRole role) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<void> removeMember(String id, String userId) =>
      throw const GroupConflictFailure(_notAvailable);

  @override
  Future<void> leave(String id) =>
      throw const GroupConflictFailure(_notAvailable);
}
