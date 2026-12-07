package com.spenticals.categories.dto;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public record CreateCategoryRequest(
        @NotBlank @NoControlChars @MaxUtf8Bytes(400) String name, // trim and 1-100 characters: NameRules (validator)
        @NotNull TransactionType type, // EXPENSE or INCOME; must equal the parent's type when parentId is given
        UUID parentId, // optional: makes this a sub-category of a top-level category
        @Size(max = 64) String icon, // optional; one of CategoryIcons.KEYS (validator)
        @Size(max = 16) String color // optional; #RRGGBB (validator)
) {
}
