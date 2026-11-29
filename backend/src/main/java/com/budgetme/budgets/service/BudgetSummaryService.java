package com.budgetme.budgets.service;

import com.budgetme.budgets.dto.SummaryResponse;
import java.security.Principal;
import java.util.UUID;

public interface BudgetSummaryService {

    SummaryResponse summary(Principal principal, UUID groupId, UUID planId);

    /** Summary of the active plan of {@code month} (YYYY-MM, null = current server month); 404 when there is none. */
    SummaryResponse current(Principal principal, UUID groupId, String month);
}
