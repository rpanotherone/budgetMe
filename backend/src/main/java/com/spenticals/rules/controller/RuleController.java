package com.spenticals.rules.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.rules.dto.RuleRequest;
import com.spenticals.rules.dto.RuleResponse;
import com.spenticals.rules.service.RuleService;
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
@RequestMapping("/groups/{groupId}/rules")
public class RuleController {

    private final RuleService service;

    public RuleController(RuleService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<RuleResponse>>> list(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Rules", service.list(principal, groupId)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<Void>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody RuleRequest request) {
        service.create(principal, groupId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Rule added", null));
    }

    @DeleteMapping("/{ruleId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID ruleId) {
        service.delete(principal, groupId, ruleId);
        return ResponseEntity.ok(ApiResponse.success("Rule deleted", null));
    }
}
