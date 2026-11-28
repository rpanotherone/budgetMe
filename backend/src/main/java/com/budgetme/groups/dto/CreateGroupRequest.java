package com.budgetme.groups.dto;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.validation.MaxUtf8Bytes;
import com.budgetme.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

public record CreateGroupRequest(
        @NotBlank @NoControlChars @MaxUtf8Bytes(400) String name, // trim and 1-100 characters: NameRules (service)
        @NotNull GroupType type // FAMILY or BUSINESS; PERSONAL is created automatically and refused here (service)
) {
}
