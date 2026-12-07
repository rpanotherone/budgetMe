package com.spenticals.groups.dto;

import com.spenticals.common.enums.MemberRole;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.OffsetDateTime;
import java.util.UUID;

/** {@code email} is present only when the caller is an ADMIN of the group; other members see the display name only. */
public record MemberResponse(
        UUID userId,
        String displayName,
        MemberRole role,
        OffsetDateTime joinedAt,
        @JsonInclude(JsonInclude.Include.NON_NULL) String email
) {
}
