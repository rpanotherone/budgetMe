package com.spenticals.groups.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.dto.ChangeMemberRoleRequest;
import com.spenticals.groups.dto.MemberResponse;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.users.entity.User;
import java.security.Principal;
import java.util.List;
import java.util.UUID;

public interface GroupMemberService {

    /** Any member may list; e-mail addresses are included only when the caller is an ADMIN. */
    List<MemberResponse> list(Principal principal, UUID groupId);

    /** ADMIN only. The last ADMIN cannot be demoted (409). */
    MemberResponse changeRole(Principal principal, UUID groupId, UUID targetUserId, ChangeMemberRoleRequest request);

    /**
     * ADMIN removes a member. Removing yourself is the leave path and is allowed for any member. The last ADMIN
     * cannot be removed (409). A PERSONAL group's membership never changes (409).
     */
    void remove(Principal principal, UUID groupId, UUID targetUserId);

    /** Any member leaves. Same guards as {@link #remove} (last admin, personal group). */
    void leave(Principal principal, UUID groupId);

    /**
     * Adds {@code user} to an ACTIVE, non-personal {@code group} that the caller of this method has already locked and
     * authorised. This is the single entry point for new memberships: join-by-code uses it today, an e-mail or phone
     * invite flow would call it after validating its own token. Requires a transaction.
     */
    GroupMember addMember(Group group, User user, MemberRole role, User invitedBy);
}
