package com.spenticals.groups.dto;

import java.time.OffsetDateTime;

public record InviteCodeResponse(String inviteCode, OffsetDateTime rotatedAt) {
}
