package com.spenticals.sync.dto;

/** What the upload added. "Skipped" plans are months for which the account already had its own plan. */
public record ImportResponse(int categoriesAdded, int categoriesMatched, int plansAdded, int plansSkipped,
        int transactionsAdded, int recurringAdded, int loansAdded, int investmentsAdded, int rulesAdded) {
}
