import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// My active groups (loading / data / error come from the AsyncValue; "empty" is an empty list).
final AutoDisposeFutureProvider<List<Group>> groupsListProvider =
    FutureProvider.autoDispose<List<Group>>(
        (ref) => ref.watch(groupsRepositoryProvider).list());

/// One group's detail (invite code for an ADMIN).
final AutoDisposeFutureProviderFamily<Group, String> groupDetailProvider =
    FutureProvider.autoDispose.family<Group, String>(
        (ref, id) => ref.watch(groupsRepositoryProvider).get(id));

/// A group's members.
final AutoDisposeFutureProviderFamily<List<GroupMember>, String>
    groupMembersProvider = FutureProvider.autoDispose
        .family<List<GroupMember>, String>(
            (ref, id) => ref.watch(groupsRepositoryProvider).members(id));

/// The signed-in user's id, to mark "You" in member lists.
final Provider<String?> currentUserIdProvider = Provider<String?>(
    (ref) => ref.watch(authSessionControllerProvider).valueOrNull?.id);

/// The group the user picked to work in (Categories today; budgets and expenses later). Null = not chosen, which
/// means the personal group. In memory only: a new session starts in the personal group.
class SelectedGroupId extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

final NotifierProvider<SelectedGroupId, String?> selectedGroupIdProvider =
    NotifierProvider<SelectedGroupId, String?>(SelectedGroupId.new);

/// The group other modules read and write in: the picked one while the user is still a member, otherwise the
/// personal group (the default), otherwise the first group. Fails with the groups error when the list fails and
/// with [GroupNotFoundFailure] when the user has no group at all.
final AutoDisposeFutureProvider<Group> currentGroupProvider =
    FutureProvider.autoDispose<Group>((ref) async {
  final groups = await ref.watch(groupsListProvider.future);
  final picked = ref.watch(selectedGroupIdProvider);
  for (final g in groups) {
    if (g.id == picked) return g;
  }
  for (final g in groups) {
    if (g.isPersonal) return g;
  }
  if (groups.isEmpty) throw const GroupNotFoundFailure('You are not in any group yet.');
  return groups.first;
});
