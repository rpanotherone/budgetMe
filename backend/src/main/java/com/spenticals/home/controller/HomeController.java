package com.spenticals.home.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.home.dto.HomeDashboardResponse;
import com.spenticals.home.service.HomeDashboardService;
import java.security.Principal;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/dashboard")
public class HomeController {

    private final HomeDashboardService service;

    public HomeController(HomeDashboardService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<HomeDashboardResponse>> dashboard(Principal principal,
            @PathVariable UUID groupId, @RequestParam(required = false) String month) {
        return ResponseEntity.ok(ApiResponse.success("Dashboard fetched", service.dashboard(principal, groupId, month)));
    }
}
