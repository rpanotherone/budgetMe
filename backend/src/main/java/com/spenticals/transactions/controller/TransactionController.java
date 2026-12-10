package com.spenticals.transactions.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.TransactionListQuery;
import com.spenticals.transactions.dto.TransactionPageResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.dto.TransactionSummaryResponse;
import com.spenticals.transactions.dto.UpdateTransactionRequest;
import com.spenticals.transactions.service.IdempotentTransactionService;
import com.spenticals.transactions.service.TransactionService;
import jakarta.validation.Valid;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/transactions")
public class TransactionController {

    private final TransactionService transactionService;

    private final IdempotentTransactionService idempotentCreate;

    public TransactionController(TransactionService transactionService, IdempotentTransactionService idempotentCreate) {
        this.transactionService = transactionService;
        this.idempotentCreate = idempotentCreate;
    }

    @PostMapping
    public ResponseEntity<ApiResponse<TransactionResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody CreateTransactionRequest request,
            @RequestHeader(name = "Idempotency-Key", required = false) UUID idempotencyKey) {
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Transaction created",
                idempotencyKey == null ? transactionService.create(principal, groupId, request)
                        : idempotentCreate.create(principal, groupId, idempotencyKey, request)));
    }

    @GetMapping
    public ResponseEntity<ApiResponse<TransactionPageResponse>> list(Principal principal, @PathVariable UUID groupId,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) UUID categoryId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) BigDecimal minAmount,
            @RequestParam(required = false) BigDecimal maxAmount,
            @RequestParam(required = false) UUID createdBy,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        TransactionListQuery query = new TransactionListQuery(type, categoryId, from, to, q, minAmount, maxAmount,
                createdBy, page, size);
        return ResponseEntity.ok(ApiResponse.success("Transactions fetched",
                transactionService.list(principal, groupId, query)));
    }

    @GetMapping("/summary")
    public ResponseEntity<ApiResponse<TransactionSummaryResponse>> summary(Principal principal,
            @PathVariable UUID groupId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return ResponseEntity.ok(ApiResponse.success("Transaction summary fetched",
                transactionService.summary(principal, groupId, from, to)));
    }

    @GetMapping("/{transactionId}")
    public ResponseEntity<ApiResponse<TransactionResponse>> get(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId) {
        return ResponseEntity.ok(ApiResponse.success("Transaction fetched",
                transactionService.get(principal, groupId, transactionId)));
    }

    @PatchMapping("/{transactionId}")
    public ResponseEntity<ApiResponse<TransactionResponse>> update(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId, @Valid @RequestBody UpdateTransactionRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Transaction updated",
                transactionService.update(principal, groupId, transactionId, request)));
    }

    @DeleteMapping("/{transactionId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId) {
        transactionService.delete(principal, groupId, transactionId);
        return ResponseEntity.ok(ApiResponse.success("Transaction deleted", null));
    }
}
