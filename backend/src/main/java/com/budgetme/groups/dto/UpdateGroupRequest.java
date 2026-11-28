package com.budgetme.groups.dto;

import com.budgetme.common.validation.MaxUtf8Bytes;
import com.budgetme.common.validation.NoControlChars;
import java.util.Map;

/** PATCH semantics: a null field is left unchanged; {@code settings}, when present, replaces the whole settings object. */
public record UpdateGroupRequest(
        @NoControlChars @MaxUtf8Bytes(400) String name,
        Map<String, Object> settings
) {
}
