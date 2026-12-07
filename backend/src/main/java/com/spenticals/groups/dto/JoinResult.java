package com.spenticals.groups.dto;

/** {@code created} is false when the caller was already a member (join is idempotent: 200 instead of 201). */
public record JoinResult(GroupResponse group, boolean created) {
}
