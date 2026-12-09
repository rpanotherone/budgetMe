package com.spenticals.sync.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.sync.dto.ImportRequest;
import com.spenticals.sync.dto.ImportResponse;
import com.spenticals.sync.service.ProfileImportService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.io.IOException;
import java.util.UUID;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import java.security.Principal;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/users/me/import")
public class ProfileImportController {

    private final ProfileImportService service;

    public ProfileImportController(ProfileImportService service) {
        this.service = service;
    }

    @PutMapping(path = "/receipts/{phoneTransactionId}",
            consumes = { MediaType.IMAGE_JPEG_VALUE, MediaType.IMAGE_PNG_VALUE })
    public ResponseEntity<ApiResponse<Void>> importReceipt(Principal principal,
            @PathVariable UUID phoneTransactionId, HttpServletRequest request) throws IOException {
        service.importReceipt(principal, phoneTransactionId, request.getInputStream());
        return ResponseEntity.ok(ApiResponse.success("Receipt saved", null));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<ImportResponse>> importProfile(Principal principal,
            @Valid @RequestBody ImportRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Profile imported", service.importProfile(principal, request)));
    }
}
