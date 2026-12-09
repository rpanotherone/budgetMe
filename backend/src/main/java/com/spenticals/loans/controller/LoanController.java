package com.spenticals.loans.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.loans.dto.LoanRequest;
import com.spenticals.loans.dto.LoanResponse;
import com.spenticals.loans.dto.PaymentRequest;
import com.spenticals.loans.service.LoanService;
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
@RequestMapping("/groups/{groupId}/loans")
public class LoanController {

    private final LoanService service;

    public LoanController(LoanService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<LoanResponse>>> list(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Loans", service.list(principal, groupId)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<LoanResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody LoanRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Loan added", service.create(principal, groupId, request)));
    }

    @DeleteMapping("/{loanId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID loanId) {
        service.delete(principal, groupId, loanId);
        return ResponseEntity.ok(ApiResponse.success("Loan deleted", null));
    }

    @PostMapping("/{loanId}/payments")
    public ResponseEntity<ApiResponse<LoanResponse>> addPayment(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID loanId, @Valid @RequestBody PaymentRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Repayment added", service.addPayment(principal, groupId, loanId, request)));
    }

    @DeleteMapping("/{loanId}/payments/{paymentId}")
    public ResponseEntity<ApiResponse<LoanResponse>> deletePayment(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID loanId, @PathVariable UUID paymentId) {
        return ResponseEntity.ok(ApiResponse.success("Repayment removed",
                service.deletePayment(principal, groupId, loanId, paymentId)));
    }
}
