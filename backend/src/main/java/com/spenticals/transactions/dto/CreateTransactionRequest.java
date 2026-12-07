package com.spenticals.transactions.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Creates one transaction. {@code type} is EXPENSE or INCOME; {@code categoryId} must be a visible category of the same
 * type. {@code txnDate} is optional: when absent the server uses today in its business timezone. The server sets the group (path), the creator (token), the plan link and the version. Fields of later modules
 * (planId, receiptUrl, isRecurring, recurrenceRule, syncDeviceId, syncVersion) are ignored if sent.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record CreateTransactionRequest(
        @NotBlank @Size(max = 16) String type,
        @NotNull BigDecimal amount,
        @NotNull UUID categoryId,
        LocalDate txnDate,
        @NoControlChars @MaxUtf8Bytes(2000) String description
) {
}
