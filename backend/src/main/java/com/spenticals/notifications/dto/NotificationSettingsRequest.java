package com.spenticals.notifications.dto;

import jakarta.validation.constraints.NotNull;

public record NotificationSettingsRequest(@NotNull Boolean pushEnabled, @NotNull Boolean emailEnabled) {
}
