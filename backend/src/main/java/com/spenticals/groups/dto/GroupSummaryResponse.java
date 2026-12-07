package com.spenticals.groups.dto;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import java.util.UUID;

public record GroupSummaryResponse(
        UUID id,
        String name,
        GroupType type,
        MemberRole myRole,
        long memberCount,
        UUID ownerId
) {
}
