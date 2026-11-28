import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/groups/data/group_models.dart';
import 'package:budgetme/features/groups/data/groups_repository.dart';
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
