package com.spenticals.common.enums;

public enum MemberRole {
    ADMIN,
    EDITOR,
    VIEWER;

    /** Roles are ordered ADMIN > EDITOR > VIEWER: true when this role is the same as or above {@code required}. */
    public boolean isAtLeast(MemberRole required) {
        return this.ordinal() <= required.ordinal();
    }
}
