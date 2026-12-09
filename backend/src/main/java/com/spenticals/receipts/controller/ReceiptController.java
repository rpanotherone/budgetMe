package com.spenticals.receipts.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.receipts.service.ReceiptService;
import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.security.Principal;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/transactions/{transactionId}/receipt")
public class ReceiptController {

    private final ReceiptService service;

    public ReceiptController(ReceiptService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<byte[]> get(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId) {
        ReceiptService.Receipt r = service.get(principal, groupId, transactionId);
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .header("X-Content-Type-Options", "nosniff")
                .contentType(MediaType.parseMediaType(r.contentType()))
                .body(r.data());
    }

    /** The body is the photo itself. */
    @PutMapping(consumes = { MediaType.IMAGE_JPEG_VALUE, MediaType.IMAGE_PNG_VALUE })
    public ResponseEntity<ApiResponse<Void>> put(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId, HttpServletRequest request) throws IOException {
        service.put(principal, groupId, transactionId, request.getInputStream());
        return ResponseEntity.ok(ApiResponse.success("Receipt saved", null));
    }

    @DeleteMapping
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID transactionId) {
        service.delete(principal, groupId, transactionId);
        return ResponseEntity.ok(ApiResponse.success("Receipt removed", null));
    }
}
