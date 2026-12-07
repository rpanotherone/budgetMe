package com.spenticals.plans.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.plans.dto.CreatePlanRequest;
import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.dto.UpdatePlanRequest;
import com.spenticals.plans.service.PlanService;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/plans")
public class PlanController {

    private final PlanService planService;

    public PlanController(PlanService planService) {
        this.planService = planService;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<PlanResponse>>> list(Principal principal, @PathVariable UUID groupId,
            @RequestParam(required = false) String month,
            @RequestParam(defaultValue = "false") boolean includeArchived) {
        return ResponseEntity.ok(ApiResponse.success("Plans fetched",
                planService.list(principal, groupId, month, includeArchived)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<PlanResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody CreatePlanRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Plan created", planService.create(principal, groupId, request)));
    }

    @GetMapping("/{planId}")
    public ResponseEntity<ApiResponse<PlanResponse>> get(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        return ResponseEntity.ok(ApiResponse.success("Plan fetched", planService.get(principal, groupId, planId)));
    }

    @PatchMapping("/{planId}")
    public ResponseEntity<ApiResponse<PlanResponse>> update(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId, @Valid @RequestBody UpdatePlanRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Plan updated",
                planService.update(principal, groupId, planId, request)));
    }

    @PostMapping("/{planId}/archive")
    public ResponseEntity<ApiResponse<PlanResponse>> archive(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        return ResponseEntity.ok(ApiResponse.success("Plan archived", planService.archive(principal, groupId, planId)));
    }

    @PostMapping("/{planId}/restore")
    public ResponseEntity<ApiResponse<PlanResponse>> restore(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        return ResponseEntity.ok(ApiResponse.success("Plan restored", planService.restore(principal, groupId, planId)));
    }

    @DeleteMapping("/{planId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        planService.delete(principal, groupId, planId);
        return ResponseEntity.ok(ApiResponse.success("Plan deleted", null));
    }
}
