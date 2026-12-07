package com.spenticals.groups.repository;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import java.util.UUID;

/** One row of "my groups": the group, my role in it and its member count, read with a single query. */
public record GroupSummaryRow(UUID id, String name, GroupType type, UUID ownerId, MemberRole role, long memberCount) {
}
