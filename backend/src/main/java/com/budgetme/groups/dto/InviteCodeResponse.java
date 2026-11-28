package com.budgetme.groups.dto;

import java.time.OffsetDateTime;

public record InviteCodeResponse(String inviteCode, OffsetDateTime rotatedAt) {
}
