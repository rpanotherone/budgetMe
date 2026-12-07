package com.spenticals.groups.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.users.entity.User;
import java.util.UUID;

/** Proof that {@code user} is a member of the active {@code group} with the role in {@code membership}. */
public record GroupAccess(Group group, GroupMember membership, User user) {

    public UUID groupId() {
        return group.getId();
    }

    public MemberRole role() {
        return membership.getRole();
    }
}
