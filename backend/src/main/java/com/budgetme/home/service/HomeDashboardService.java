package com.budgetme.home.service;

import com.budgetme.home.dto.HomeDashboardResponse;
import java.security.Principal;
import java.util.UUID;

/** Read-only Home dashboard of a group; any member (VIEWER included) may read it. */
public interface HomeDashboardService {

    /** {@code month} is {@code YYYY-MM}; null or blank means the current server month. */
    HomeDashboardResponse dashboard(Principal principal, UUID groupId, String month);
}
