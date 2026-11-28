package com.budgetme.groups.repository;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.enums.MemberRole;
import java.util.UUID;

/** One row of "my groups": the group, my role in it and its member count, read with a single query. */
public record GroupSummaryRow(UUID id, String name, GroupType type, UUID ownerId, MemberRole role, long memberCount) {
}
