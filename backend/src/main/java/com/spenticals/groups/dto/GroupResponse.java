package com.spenticals.groups.dto;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.util.Map;
import java.util.UUID;

/** {@code inviteCode} is present only for an ADMIN of a non-personal group. */
public record GroupResponse(
        UUID id,
        String name,
        GroupType type,
        MemberRole myRole,
        long memberCount,
        UUID ownerId,
        @JsonInclude(JsonInclude.Include.NON_NULL) String inviteCode,
        Map<String, Object> settings
) {
}
