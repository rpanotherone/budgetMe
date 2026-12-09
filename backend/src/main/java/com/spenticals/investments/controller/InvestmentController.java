package com.spenticals.investments.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.investments.dto.InvestmentRequest;
import com.spenticals.investments.dto.InvestmentResponse;
import com.spenticals.investments.dto.ValueRequest;
import com.spenticals.investments.service.InvestmentService;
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
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/investments")
public class InvestmentController {

    private final InvestmentService service;

    public InvestmentController(InvestmentService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<InvestmentResponse>>> list(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Investments", service.list(principal, groupId)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<InvestmentResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody InvestmentRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Investment added", service.create(principal, groupId, request)));
    }

    @PatchMapping("/{id}")
    public ResponseEntity<ApiResponse<InvestmentResponse>> updateValue(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID id, @Valid @RequestBody ValueRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Value updated",
                service.updateValue(principal, groupId, id, request.currentValue())));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID id) {
        service.delete(principal, groupId, id);
        return ResponseEntity.ok(ApiResponse.success("Investment removed", null));
    }
}
