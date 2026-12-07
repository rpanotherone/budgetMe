package com.spenticals.budgets.controller;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationResponse;
import com.spenticals.budgets.dto.BulkAllocationsRequest;
import com.spenticals.budgets.dto.PatchThresholdRequest;
import com.spenticals.budgets.dto.PutAllocationRequest;
import com.spenticals.budgets.service.AllocationService;
import com.spenticals.common.web.ApiResponse;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/plans/{planId}/allocations")
public class AllocationController {

    private final AllocationService allocationService;

    public AllocationController(AllocationService allocationService) {
        this.allocationService = allocationService;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<AllocationListResponse>> list(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        return ResponseEntity.ok(ApiResponse.success("Allocations fetched",
                allocationService.list(principal, groupId, planId)));
    }

    @PutMapping
    public ResponseEntity<ApiResponse<AllocationListResponse>> replaceAll(Principal principal,
            @PathVariable UUID groupId, @PathVariable UUID planId, @Valid @RequestBody BulkAllocationsRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Allocations saved",
                allocationService.replaceAll(principal, groupId, planId, request)));
    }

    @PutMapping("/{categoryId}")
    public ResponseEntity<ApiResponse<AllocationResponse>> put(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId, @PathVariable UUID categoryId, @Valid @RequestBody PutAllocationRequest request) {
        AllocationService.AllocationWrite write =
                allocationService.put(principal, groupId, planId, categoryId, request);
        return ResponseEntity.status(write.created() ? HttpStatus.CREATED : HttpStatus.OK)
                .body(ApiResponse.success(write.created() ? "Allocation created" : "Allocation updated",
                        write.allocation()));
    }

    @PatchMapping("/{categoryId}")
    public ResponseEntity<ApiResponse<AllocationResponse>> patchThreshold(Principal principal,
            @PathVariable UUID groupId, @PathVariable UUID planId, @PathVariable UUID categoryId,
            @Valid @RequestBody PatchThresholdRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Allocation updated",
                allocationService.patchThreshold(principal, groupId, planId, categoryId, request)));
    }

    @DeleteMapping("/{categoryId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId, @PathVariable UUID categoryId) {
        allocationService.delete(principal, groupId, planId, categoryId);
        return ResponseEntity.ok(ApiResponse.success("Allocation deleted", null));
    }
}
