package com.spenticals.users.controller;

import com.spenticals.auth.service.AccountDeletionService;
import com.spenticals.common.web.ApiResponse;
import com.spenticals.users.dto.DeleteAccountRequest;
import jakarta.servlet.http.HttpServletRequest;
import com.spenticals.users.dto.UpdateUserProfileRequest;
import com.spenticals.users.dto.UserProfileResponse;
import com.spenticals.users.service.UserProfileService;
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
@RequestMapping("/users")
public class UserController {

    private final UserProfileService userProfileService;

    private final AccountDeletionService accountDeletionService;

    public UserController(UserProfileService userProfileService, AccountDeletionService accountDeletionService) {
        this.userProfileService = userProfileService;
        this.accountDeletionService = accountDeletionService;
    }

    /** Permanently deletes the account and its personal data. POST (not DELETE) because it carries the password. */
    @PostMapping("/me/delete")
    public ResponseEntity<ApiResponse<Void>> deleteCurrentUser(
            Principal principal,
            @Valid @RequestBody DeleteAccountRequest request,
            HttpServletRequest http) {
        accountDeletionService.delete(principal, request.password(), http.getRemoteAddr());
        return ResponseEntity.ok(ApiResponse.success("Account deleted", null));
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
