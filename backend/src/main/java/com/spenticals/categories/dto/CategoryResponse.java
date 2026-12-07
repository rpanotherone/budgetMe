package com.spenticals.categories.dto;

import com.spenticals.common.enums.TransactionType;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.util.List;
import java.util.UUID;

/**
 * One category as a group sees it. {@code name}, {@code icon} and {@code color} are EFFECTIVE values (the group's
 * override for a system category, otherwise the category's own). {@code defaultName} is the shared name of a system
 * category (null for custom ones) so the UI can show "renamed from". {@code childCount} counts the sub-categories that
 * are not archived (hidden ones included). {@code children} is present only in the tree listing.
 */
public record CategoryResponse(
        UUID id,
        UUID parentId,
        TransactionType type,
        String name,
        String defaultName,
        String icon,
        String color,
        boolean isSystem,
        boolean hidden,
        boolean archived,
        boolean overridden,
        int sortOrder,
        int childCount,
        @JsonInclude(JsonInclude.Include.NON_NULL) List<CategoryResponse> children
) {
}
