package com.spenticals.budgets.service;

import com.spenticals.budgets.dto.SummaryResponse;
import java.security.Principal;
import java.time.YearMonth;
import java.util.Optional;
import java.util.UUID;

public interface BudgetSummaryService {

    SummaryResponse summary(Principal principal, UUID groupId, UUID planId);

    /** Summary of the active plan of {@code month} (YYYY-MM, null = current server month); 404 when there is none. */
    SummaryResponse current(Principal principal, UUID groupId, String month);

    /**
     * Summary of the active plan of {@code month}, empty when there is none. NO access check: the caller must already
     * hold a {@code GroupAccess} for {@code groupId} (used by the Home dashboard, which authorises once).
     */
    Optional<SummaryResponse> summaryOfMonth(UUID groupId, YearMonth month);
}
