package com.spenticals.transactions.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Partial update: absent or null fields stay unchanged; a blank {@code description} clears it. At least one field
 * besides {@code version} is required. {@code version} must be the version the client last read (409 otherwise).
 * {@code type} may be sent for convenience but cannot change (400 when it differs).
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record UpdateTransactionRequest(
        @NotNull Long version,
        @Size(max = 16) String type,
        BigDecimal amount,
        UUID categoryId,
        LocalDate txnDate,
        @NoControlChars @MaxUtf8Bytes(2000) String description
) {
}
