package com.spenticals.transactions.dto;

import java.util.UUID;

/** Who created a transaction: id and display name only, never the e-mail. */
public record CreatedByResponse(UUID id, String name) {
}
