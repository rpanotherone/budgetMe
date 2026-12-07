package com.spenticals.groups.dto;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

public record CreateGroupRequest(
        @NotBlank @NoControlChars @MaxUtf8Bytes(400) String name, // trim and 1-100 characters: NameRules (service)
        @NotNull GroupType type // FAMILY or BUSINESS; PERSONAL is created automatically and refused here (service)
) {
}
