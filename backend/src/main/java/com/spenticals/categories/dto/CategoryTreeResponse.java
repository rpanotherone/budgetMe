package com.spenticals.categories.dto;

import java.util.List;
import java.util.Map;

/**
 * The category screens' payload: parents with their children (two levels) and the number of top-level categories per
 * type for the tab labels. {@code counts} follows includeHidden/includeArchived but ignores the {@code type} filter,
 * so both tab labels can be drawn from one call.
 */
public record CategoryTreeResponse(
        Map<String, Integer> counts,
        List<CategoryResponse> categories
) {
}
