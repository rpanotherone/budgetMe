import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/local_groups_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Groups API (docs/groups/GROUPS_API.md). Every method throws a [GroupFailure] on an API or network error.
abstract class GroupsRepository {
  /// My active groups: the personal group first, then by type and name.
  Future<List<Group>> list();

  Future<Group> create({required String name, required GroupType type});

  /// Detail; carries the invite code when I am an ADMIN of a non-personal group.
  Future<Group> get(String id);

  Future<Group> rename(String id, String name);

  /// Soft delete (ADMIN, not the personal group).
  Future<void> delete(String id);

  Future<JoinResult> join(String inviteCode);

  Future<InviteRotation> rotateInvite(String id);

  Future<List<GroupMember>> members(String id);

  Future<GroupMember> changeRole(String id, String userId, GroupRole role);

  Future<void> removeMember(String id, String userId);

  Future<void> leave(String id);
}

/// Real implementation over the shared authenticated Dio client (Bearer token + refresh handled by the
/// interceptor).
class HttpGroupsRepository implements GroupsRepository {
  const HttpGroupsRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapGroupError(e);
    }
  }

  @override
  Future<List<Group>> list() => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groups);
        return parseDataList(r.data, Group.fromJson);
      });

  @override
  Future<Group> create({required String name, required GroupType type}) =>
      _run(() async {
        final r = await _dio.post<Object?>(
          ApiEndpoints.groups,
          data: <String, dynamic>{'name': name, 'type': type.apiValue},
        );
        return parseData(r.data, Group.fromJson);
      });

  @override
  Future<Group> get(String id) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.group(id));
        return parseData(r.data, Group.fromJson);
      });

  @override
  Future<Group> rename(String id, String name) => _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.group(id),
          data: <String, dynamic>{'name': name},
        );
        return parseData(r.data, Group.fromJson);
      });

  @override
  Future<void> delete(String id) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.group(id));
      });

  @override
  Future<JoinResult> join(String inviteCode) => _run(() async {
        final r = await _dio.post<Object?>(
          ApiEndpoints.groupsJoin,
          data: <String, dynamic>{'inviteCode': inviteCode},
        );
        return JoinResult(
          group: parseData(r.data, Group.fromJson),
          // 201 = joined now, 200 = already a member.
          alreadyMember: r.statusCode == 200,
        );
      });

  @override
  Future<InviteRotation> rotateInvite(String id) => _run(() async {
        final r = await _dio.post<Object?>(ApiEndpoints.groupInviteRotate(id));
        return parseData(r.data, InviteRotation.fromJson);
      });

  @override
  Future<List<GroupMember>> members(String id) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupMembers(id));
        return parseDataList(r.data, GroupMember.fromJson);
      });

  @override
  Future<GroupMember> changeRole(String id, String userId, GroupRole role) =>
      _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.groupMember(id, userId),
          data: <String, dynamic>{'role': role.apiValue},
        );
        return parseData(r.data, GroupMember.fromJson);
      });

  @override
  Future<void> removeMember(String id, String userId) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupMember(id, userId));
      });

  @override
  Future<void> leave(String id) => _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupLeave(id));
      });
}

/// The repository the app uses. Tests override it with `MockGroupsRepository`.
final Provider<GroupsRepository> groupsRepositoryProvider =
    Provider<GroupsRepository>(
  (Ref ref) {
    if (ref.watch(dataSourceProvider) == DataSource.local) {
      final session = ref.watch(activeLocalSessionProvider);
      if (session == null) {
        throw StateError('No local profile is unlocked');
      }
      return LocalGroupsRepository(session);
    }
    return HttpGroupsRepository(ref.watch(dioProvider));
  },
);
