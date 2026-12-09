package com.spenticals.splits.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.splits.dto.SettlementRequest;
import com.spenticals.splits.dto.SplitOverview;
import com.spenticals.splits.dto.SplitRequest;
import com.spenticals.splits.service.SplitService;
import jakarta.validation.Valid;
import java.security.Principal;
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
@RequestMapping("/groups/{groupId}/splits")
public class SplitController {

    private final SplitService service;

    public SplitController(SplitService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<SplitOverview>> overview(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Splits", service.overview(principal, groupId)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<Void>> add(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody SplitRequest request) {
        service.addSplit(principal, groupId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Split saved", null));
    }

    @DeleteMapping("/{splitId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID splitId) {
        service.deleteSplit(principal, groupId, splitId);
        return ResponseEntity.ok(ApiResponse.success("Split deleted", null));
    }

    @PostMapping("/settlements")
    public ResponseEntity<ApiResponse<Void>> settle(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody SettlementRequest request) {
        service.addSettlement(principal, groupId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Payment recorded", null));
    }

    @DeleteMapping("/settlements/{settlementId}")
    public ResponseEntity<ApiResponse<Void>> deleteSettlement(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID settlementId) {
        service.deleteSettlement(principal, groupId, settlementId);
        return ResponseEntity.ok(ApiResponse.success("Payment removed", null));
    }
}
