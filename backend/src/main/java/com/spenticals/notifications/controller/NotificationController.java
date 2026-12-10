package com.spenticals.notifications.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.notifications.dto.DeviceRemoveRequest;
import com.spenticals.notifications.dto.DeviceRequest;
import com.spenticals.notifications.dto.NotificationSettings;
import com.spenticals.notifications.dto.NotificationSettingsRequest;
import com.spenticals.notifications.service.NotificationSettingsService;
import jakarta.validation.Valid;
import java.security.Principal;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/users/me")
public class NotificationController {

    private final NotificationSettingsService service;

    public NotificationController(NotificationSettingsService service) {
        this.service = service;
    }

    @GetMapping("/notification-settings")
    public ResponseEntity<ApiResponse<NotificationSettings>> get(Principal principal) {
        return ResponseEntity.ok(ApiResponse.success("Notification settings", service.get(principal)));
    }

    @PutMapping("/notification-settings")
    public ResponseEntity<ApiResponse<NotificationSettings>> update(Principal principal,
            @Valid @RequestBody NotificationSettingsRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Notification settings saved",
                service.update(principal, request.pushEnabled(), request.emailEnabled())));
    }

    @PostMapping("/devices")
    public ResponseEntity<ApiResponse<Void>> register(Principal principal, @Valid @RequestBody DeviceRequest request) {
        service.register(principal, request.token(), request.platform());
        return ResponseEntity.ok(ApiResponse.success("Device registered", null));
    }

    @PostMapping("/devices/remove")
    public ResponseEntity<ApiResponse<Void>> unregister(Principal principal,
            @Valid @RequestBody DeviceRemoveRequest request) {
        service.unregister(principal, request.token());
        return ResponseEntity.ok(ApiResponse.success("Device removed", null));
    }
}
