package com.spenticals.groups.mapper;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.GroupSummaryResponse;
import com.spenticals.groups.dto.MemberResponse;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.repository.GroupSummaryRow;
import org.springframework.stereotype.Component;

@Component
public class GroupMapper {

    static final String ANONYMOUS_NAME = "Member";

    /** The invite code is shown only to an ADMIN and never for a PERSONAL group (it cannot be joined). */
    public GroupResponse toResponse(Group group, MemberRole myRole, long memberCount) {
        boolean showCode = myRole == MemberRole.ADMIN && group.getType() != GroupType.PERSONAL;
        return new GroupResponse(group.getId(), group.getName(), group.getType(), myRole, memberCount,
                group.getOwner() == null ? null : group.getOwner().getId(),
                showCode ? group.getInviteCode() : null, group.getSettingsJson());
    }

    public GroupSummaryResponse toSummary(GroupSummaryRow row) {
        return new GroupSummaryResponse(row.id(), row.name(), row.type(), row.role(), row.memberCount(), row.ownerId());
    }

    public MemberResponse toMember(GroupMember member, boolean includeEmail) {
        String name = member.getUser().getFullName();
        return new MemberResponse(member.getUser().getId(), name == null || name.isBlank() ? ANONYMOUS_NAME : name,
                member.getRole(), member.getJoinedAt(), includeEmail ? member.getUser().getEmail() : null);
    }
}
