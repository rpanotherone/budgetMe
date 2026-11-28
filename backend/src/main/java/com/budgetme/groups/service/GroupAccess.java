package com.budgetme.groups.service;

import com.budgetme.common.enums.MemberRole;
import com.budgetme.groups.entity.Group;
import com.budgetme.groups.entity.GroupMember;
import com.budgetme.users.entity.User;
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
