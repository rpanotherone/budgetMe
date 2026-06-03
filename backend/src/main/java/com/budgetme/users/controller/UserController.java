package com.budgetme.users.controller;

import com.budgetme.common.web.ApiResponse;
import com.budgetme.users.dto.UpdateUserProfileRequest;
import com.budgetme.users.dto.UserProfileResponse;
import com.budgetme.users.service.UserProfileService;
import jakarta.validation.Valid;
import java.security.Principal;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/users")
public class UserController {

    private final UserProfileService userProfileService;

    public UserController(UserProfileService userProfileService) {
        this.userProfileService = userProfileService;
    }

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserProfileResponse>> getCurrentUser(Principal principal) {
        return ResponseEntity.ok(ApiResponse.success("Current user profile fetched",
                userProfileService.getCurrentUser(principal)));
    }

    @PutMapping("/me")
    public ResponseEntity<ApiResponse<UserProfileResponse>> updateCurrentUser(
            Principal principal,
            @Valid @RequestBody UpdateUserProfileRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Current user profile updated",
                userProfileService.updateCurrentUser(principal, request)));
    }
}
