package com.spenticals.categories.dto;

import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.Size;
import java.util.UUID;

/**
 * Partial update; an absent (or null) field is left unchanged.
 * <ul>
 *   <li>custom category: {@code name}, {@code icon}, {@code color}, move with {@code parentId} (under that top-level
 *   category) or {@code makeTopLevel=true}; a blank icon or colour clears it;</li>
 *   <li>system category: only {@code displayName}, {@code icon}, {@code color} (the group's override); a blank value
 *   removes that override.</li>
 * </ul>
 */
public record UpdateCategoryRequest(
        @NoControlChars @MaxUtf8Bytes(400) String name,
        @NoControlChars @MaxUtf8Bytes(400) String displayName,
        @Size(max = 64) String icon,
        @Size(max = 16) String color,
        UUID parentId,
        Boolean makeTopLevel
) {
}
