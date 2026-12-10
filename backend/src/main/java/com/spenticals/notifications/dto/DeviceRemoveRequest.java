package com.spenticals.notifications.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record DeviceRemoveRequest(@NotBlank @Size(max = 4096) String token) {
}
