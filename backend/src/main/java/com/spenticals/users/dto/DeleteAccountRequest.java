package com.spenticals.users.dto;

import com.spenticals.common.validation.MaxUtf8Bytes;
import jakarta.validation.constraints.NotBlank;

public record DeleteAccountRequest(@NotBlank @MaxUtf8Bytes(72) String password) {
}
