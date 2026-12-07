package com.spenticals.groups.dto;

import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record JoinGroupRequest(
        @NotBlank @Size(max = 64) @NoControlChars String inviteCode
) {
}
