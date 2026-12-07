import 'package:spenticals/core/network/api_response.dart';

/// Group kind (docs/groups/GROUPS_API.md). Only [family] and [business] can be created by the user; [personal] is
/// created by the server at registration.
enum GroupType {
  personal('Personal'),
  family('Family'),
  business('Business');

  const GroupType(this.label);

  final String label;

  /// Values the user may pick when creating a group.
  static const List<GroupType> creatable = <GroupType>[family, business];

  String get apiValue => name.toUpperCase();

  static GroupType parse(Object? raw) {
    final value = '$raw'.toUpperCase();
    for (final t in GroupType.values) {
      if (t.apiValue == value) return t;
    }
    throw const ApiFormatException();
  }
}

/// A member's role.
enum GroupRole {
  admin('Admin'),
  editor('Editor'),
  viewer('Viewer');

  const GroupRole(this.label);

  final String label;

  String get apiValue => name.toUpperCase();

  bool get isAdmin => this == admin;

  /// ADMIN and EDITOR may change shared data (categories, ...); a VIEWER only reads.
  bool get canWrite => this != viewer;

  static GroupRole parse(Object? raw) {
    final value = '$raw'.toUpperCase();
    for (final r in GroupRole.values) {
      if (r.apiValue == value) return r;
    }
    throw const ApiFormatException();
  }
}

/// A group as `GET /groups` (summary) and `GET /groups/{id}` (detail) return it. [inviteCode] is only present on
/// the detail of a non-personal group and only for an ADMIN; [settings] only on the detail.
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.type,
    required this.myRole,
    required this.memberCount,
    this.ownerId,
    this.inviteCode,
    this.settings,
  });

  factory Group.fromJson(Map<String, dynamic> json) {
    final settings = json['settings'];
    return Group(
      id: json['id'] as String,
      name: json['name'] as String,
      type: GroupType.parse(json['type']),
      myRole: GroupRole.parse(json['myRole']),
      memberCount: (json['memberCount'] as num).toInt(),
      ownerId: json['ownerId'] as String?,
      inviteCode: json['inviteCode'] as String?,
      settings: settings is Map<String, dynamic> ? settings : null,
    );
  }

  final String id;
  final String name;
  final GroupType type;
  final GroupRole myRole;
  final int memberCount;
  final String? ownerId;
  final String? inviteCode;
  final Map<String, dynamic>? settings;

  bool get isPersonal => type == GroupType.personal;
  bool get iAmAdmin => myRole.isAdmin;

  // The personal group can only be renamed: it cannot be left, deleted, shared or have its members changed.
  bool get canRename => iAmAdmin;

  /// May create, edit, hide, archive and delete the group's categories (ADMIN, EDITOR).
  bool get canEditCategories => myRole.canWrite;
  bool get canLeave => !isPersonal;
  bool get canDelete => iAmAdmin && !isPersonal;
  bool get canManageMembers => iAmAdmin && !isPersonal;
  bool get canSeeInvite => iAmAdmin && !isPersonal && inviteCode != null;

  String get memberCountLabel =>
      memberCount == 1 ? '1 member' : '$memberCount members';

  /// First letter for the avatar.
  String get initial {
    final trimmed = name.trim();
    return trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  Group copyWith({String? name, int? memberCount}) => Group(
        id: id,
        name: name ?? this.name,
        type: type,
        myRole: myRole,
        memberCount: memberCount ?? this.memberCount,
        ownerId: ownerId,
        inviteCode: inviteCode,
        settings: settings,
      );
}

/// A member row from `GET /groups/{id}/members`. [email] is only sent when the caller is an ADMIN.
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.displayName,
    required this.role,
    this.joinedAt,
    this.email,
  });

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    final joined = json['joinedAt'] as String?;
    return GroupMember(
      userId: json['userId'] as String,
      displayName: (json['displayName'] as String?) ?? '',
      role: GroupRole.parse(json['role']),
      joinedAt: joined == null ? null : DateTime.parse(joined),
      email: json['email'] as String?,
    );
  }

  final String userId;
  final String displayName;
  final GroupRole role;
  final DateTime? joinedAt;
  final String? email;

  /// Name for display; falls back to the e-mail, then a generic label.
  String get shownName {
    final n = displayName.trim();
    if (n.isNotEmpty) return n;
    return email ?? 'Member';
  }

  String get initial =>
      String.fromCharCode(shownName.runes.first).toUpperCase();
}

/// `POST /groups/{id}/invite/rotate` result.
class InviteRotation {
  const InviteRotation({required this.inviteCode, this.rotatedAt});

  factory InviteRotation.fromJson(Map<String, dynamic> json) {
    final at = json['rotatedAt'] as String?;
    return InviteRotation(
      inviteCode: json['inviteCode'] as String,
      rotatedAt: at == null ? null : DateTime.parse(at),
    );
  }

  final String inviteCode;
  final DateTime? rotatedAt;
}

/// Result of joining by code: 201 = joined now, 200 = was already a member (role unchanged).
class JoinResult {
  const JoinResult({required this.group, required this.alreadyMember});

  final Group group;
  final bool alreadyMember;
}
