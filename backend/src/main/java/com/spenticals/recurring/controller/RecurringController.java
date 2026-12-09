package com.spenticals.recurring.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.recurring.dto.RecurringRequest;
import com.spenticals.recurring.dto.RecurringResponse;
import com.spenticals.recurring.dto.RecurringRunResponse;
import com.spenticals.recurring.service.RecurringService;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/recurring")
public class RecurringController {

    private final RecurringService service;

    public RecurringController(RecurringService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<RecurringResponse>>> list(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Recurring items", service.list(principal, groupId)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<RecurringResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody RecurringRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Recurring item created", service.create(principal, groupId, request)));
    }

    @DeleteMapping("/{ruleId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID ruleId) {
        service.delete(principal, groupId, ruleId);
        return ResponseEntity.ok(ApiResponse.success("Recurring item stopped", null));
    }

    /** Adds every entry that came due up to today. Safe to call as often as you like. */
    @PostMapping("/process")
    public ResponseEntity<ApiResponse<RecurringRunResponse>> process(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Recurring items processed", service.process(principal, groupId)));
    }
}
