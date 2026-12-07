package com.spenticals.groups.dto;

import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** The role is a plain string so an unknown value gets a clear 400 from the service instead of a body parse error. */
public record ChangeMemberRoleRequest(
        @NotBlank @Size(max = 32) @NoControlChars String role
) {
}
