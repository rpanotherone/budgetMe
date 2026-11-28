package com.budgetme.groups.dto;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.enums.MemberRole;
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
