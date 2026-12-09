package com.spenticals.recurring.dto;

/** {@code created}: entries added to Activity; {@code skipped}: rules that could not run (for example an archived category). */
public record RecurringRunResponse(int created, int skipped) {
}
