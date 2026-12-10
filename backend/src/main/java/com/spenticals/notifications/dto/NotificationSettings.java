package com.spenticals.notifications.dto;

/** {@code pushAvailable} / {@code emailAvailable}: whether this server can send on that channel to this person. */
public record NotificationSettings(boolean pushEnabled, boolean emailEnabled, boolean pushAvailable,
        boolean emailAvailable) {
}
