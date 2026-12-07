package com.spenticals.groups.validator;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.common.text.NameRules;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;
import org.springframework.stereotype.Component;

/** Input rules of the groups module that are not plain bean-validation annotations. */
@Component
public class GroupValidator {

    public static final String INVITE_INVALID_MESSAGE = "Invite code is invalid or no longer active";
    public static final String ROLE_MESSAGE = "role must be one of ADMIN, EDITOR, VIEWER";
    static final int MAX_SETTINGS_JSON_CHARS = 4096;
    private static final Pattern INVITE_SHAPE = Pattern.compile("[A-Z0-9]{8,20}");
    private static final ObjectMapper JSON = new ObjectMapper();

    /** Trim, NFC, 1-100 characters, no control characters (shared NameRules). */
    public String normalizeName(String raw) {
        return NameRules.normalize(raw, "name");
    }

    /** Unknown or missing role: 400. */
    public MemberRole parseRole(String raw) {
        if (raw == null) {
            throw new BadRequestException(ROLE_MESSAGE);
        }
        try {
            return MemberRole.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException unknown) {
            throw new BadRequestException(ROLE_MESSAGE);
        }
    }

    /**
     * Upper-cases and trims the code. A code of the wrong shape is answered exactly like a code that matches nothing
     * (404), so the response never tells a guesser anything about the code format.
     */
    public String normalizeInviteCode(String raw) {
        String code = raw == null ? "" : raw.trim().toUpperCase(Locale.ROOT);
        if (!INVITE_SHAPE.matcher(code).matches()) {
            throw new ResourceNotFoundException(INVITE_INVALID_MESSAGE);
        }
        return code;
    }

    /** Settings are free-form JSON but bounded (a client could otherwise store megabytes per group). */
    public Map<String, Object> validateSettings(Map<String, Object> settings) {
        try {
            if (JSON.writeValueAsString(settings).length() > MAX_SETTINGS_JSON_CHARS) {
                throw new BadRequestException(
                        "settings must be at most " + MAX_SETTINGS_JSON_CHARS + " characters of JSON");
            }
        } catch (JsonProcessingException e) {
            throw new BadRequestException("settings is not valid JSON");
        }
        return settings;
    }
}
