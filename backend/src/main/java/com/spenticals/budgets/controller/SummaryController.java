package com.spenticals.budgets.controller;

import com.spenticals.budgets.dto.SummaryResponse;
import com.spenticals.budgets.service.BudgetSummaryService;
import com.spenticals.common.web.ApiResponse;
import java.security.Principal;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/plans")
public class SummaryController {

    private final BudgetSummaryService summaryService;

    public SummaryController(BudgetSummaryService summaryService) {
        this.summaryService = summaryService;
    }

    /** The summary of the active plan of a month ({@code month=YYYY-MM}, default: the current server month). */
    @GetMapping("/current")
    public ResponseEntity<ApiResponse<SummaryResponse>> current(Principal principal, @PathVariable UUID groupId,
            @RequestParam(required = false) String month) {
        return ResponseEntity.ok(ApiResponse.success("Summary fetched", summaryService.current(principal, groupId, month)));
    }

    @GetMapping("/{planId}/summary")
    public ResponseEntity<ApiResponse<SummaryResponse>> summary(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID planId) {
        return ResponseEntity.ok(ApiResponse.success("Summary fetched", summaryService.summary(principal, groupId, planId)));
    }
}
