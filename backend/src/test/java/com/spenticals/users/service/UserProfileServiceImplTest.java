package com.spenticals.users.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.users.dto.UpdateUserProfileRequest;
import com.spenticals.users.dto.UserProfileResponse;
import com.spenticals.users.entity.User;
import com.spenticals.users.mapper.UserProfileMapper;
import com.spenticals.users.repository.UserRepository;
import java.security.Principal;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class UserProfileServiceImplTest {

    @Mock
    private UserRepository userRepository;

    private UserProfileServiceImpl userProfileService;

    @BeforeEach
    void setUp() {
        userProfileService = new UserProfileServiceImpl(userRepository, new UserProfileMapper());
    }

    @Test
    void getCurrentUserReturnsProfileForAuthenticatedPrincipal() {
        User user = user();
        when(userRepository.findByEmailIgnoreCase("user@example.com")).thenReturn(Optional.of(user));

        UserProfileResponse response = userProfileService.getCurrentUser(principal("user@example.com"));

        assertThat(response.id()).isEqualTo(user.getId());
        assertThat(response.email()).isEqualTo("user@example.com");
        assertThat(response.fullName()).isEqualTo("Existing User");
        assertThat(response.status()).isEqualTo(UserStatus.ACTIVE);
    }

    @Test
    void updateCurrentUserUpdatesOnlyProvidedFields() {
        User user = user();
        when(userRepository.findByEmailIgnoreCase("user@example.com")).thenReturn(Optional.of(user));
        when(userRepository.saveAndFlush(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));

        UpdateUserProfileRequest request = new UpdateUserProfileRequest(
                null,
                "Updated User",
                null,
                "usd",
                null);

        UserProfileResponse response = userProfileService.updateCurrentUser(principal("user@example.com"), request);

        assertThat(response.fullName()).isEqualTo("Updated User");
        assertThat(response.preferredCurrency()).isEqualTo("USD");
        assertThat(response.phone()).isEqualTo("+911234567890");
        assertThat(response.avatarUrl()).isEqualTo("https://cdn.example.com/avatar.png");
        assertThat(response.locale()).isEqualTo("en-IN");
        verify(userRepository).saveAndFlush(user);
    }

    @Test
    void getCurrentUserRejectsMissingPrincipal() {
        assertThatThrownBy(() -> userProfileService.getCurrentUser(null))
                .isInstanceOf(UnauthorizedException.class)
                .hasMessage("Authenticated user is required");
    }

    @Test
    void getCurrentUserRejectsUnknownUser() {
        when(userRepository.findByEmailIgnoreCase("missing@example.com")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> userProfileService.getCurrentUser(principal("missing@example.com")))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessage("Current user profile was not found");
    }

    private Principal principal(String name) {
        return () -> name;
    }

    private User user() {
        User user = new User();
        user.setId(UUID.fromString("7a634ce3-bd76-4e2f-8c70-e48f8a3bb4b8"));
        user.setEmail("user@example.com");
        user.setPhone("+911234567890");
        user.setPasswordHash("hash");
        user.setFullName("Existing User");
        user.setAvatarUrl("https://cdn.example.com/avatar.png");
        user.setStatus(UserStatus.ACTIVE);
        user.setEmailVerified(true);
        user.setPreferredCurrency("INR");
        user.setLocale("en-IN");
        return user;
    }
}
