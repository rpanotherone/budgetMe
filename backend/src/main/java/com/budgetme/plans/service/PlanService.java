package com.budgetme.plans.service;

import com.budgetme.plans.dto.CreatePlanRequest;
import com.budgetme.plans.dto.PlanResponse;
import com.budgetme.plans.dto.UpdatePlanRequest;
import java.security.Principal;
import java.util.List;
import java.util.UUID;

/** Monthly plans of a group. Reads need membership; writes need ADMIN or EDITOR and lock the group row. */
public interface PlanService {

    List<PlanResponse> list(Principal principal, UUID groupId, String month, boolean includeArchived);

    PlanResponse create(Principal principal, UUID groupId, CreatePlanRequest request);

    PlanResponse get(Principal principal, UUID groupId, UUID planId);

    PlanResponse update(Principal principal, UUID groupId, UUID planId, UpdatePlanRequest request);

    PlanResponse archive(Principal principal, UUID groupId, UUID planId);

    PlanResponse restore(Principal principal, UUID groupId, UUID planId);

    void delete(Principal principal, UUID groupId, UUID planId);
}
