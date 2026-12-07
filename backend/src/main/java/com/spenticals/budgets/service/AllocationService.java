package com.spenticals.budgets.service;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationResponse;
import com.spenticals.budgets.dto.BulkAllocationsRequest;
import com.spenticals.budgets.dto.PatchThresholdRequest;
import com.spenticals.budgets.dto.PutAllocationRequest;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.plans.entity.Plan;
import java.security.Principal;
import java.util.UUID;

/** Budget allocations of a plan. Reads need membership; writes need ADMIN or EDITOR and lock the group row. */
public interface AllocationService {

    /** Result of a single upsert: {@code created} is true when the category had no allocation before (HTTP 201). */
    record AllocationWrite(AllocationResponse allocation, boolean created) {
    }

    /** How many allocations a copy took over and how many it had to skip (archived or hidden category). */
    record CopyResult(int copied, int skipped) {
    }

    AllocationListResponse list(Principal principal, UUID groupId, UUID planId);

    AllocationWrite put(Principal principal, UUID groupId, UUID planId, UUID categoryId, PutAllocationRequest request);

    AllocationResponse patchThreshold(Principal principal, UUID groupId, UUID planId, UUID categoryId,
            PatchThresholdRequest request);

    void delete(Principal principal, UUID groupId, UUID planId, UUID categoryId);

    /** Atomically replaces the whole set (and optionally the plan total). */
    AllocationListResponse replaceAll(Principal principal, UUID groupId, UUID planId, BulkAllocationsRequest request);

    /**
     * Copies the allocations of {@code from} into the (new, empty) plan {@code to}; allocations whose category is
     * archived or hidden for the group are skipped. Must run inside the caller's write transaction (group row locked).
     */
    CopyResult copyAllocations(GroupAccess access, Plan from, Plan to);
}
