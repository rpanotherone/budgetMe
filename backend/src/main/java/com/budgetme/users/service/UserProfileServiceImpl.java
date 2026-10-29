package com.budgetme.users.service;

import com.budgetme.common.exception.ResourceNotFoundException;
import com.budgetme.common.text.NameRules;
import com.budgetme.common.exception.UnauthorizedException;
import com.budgetme.users.dto.UpdateUserProfileRequest;
import com.budgetme.users.dto.UserProfileResponse;
import com.budgetme.users.entity.User;
import com.budgetme.users.mapper.UserProfileMapper;
import com.budgetme.users.repository.UserRepository;
import java.security.Principal;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserProfileServiceImpl implements UserProfileService {

    private final UserRepository userRepository;
    private final UserProfileMapper userProfileMapper;

    public UserProfileServiceImpl(UserRepository userRepository, UserProfileMapper userProfileMapper) {
        this.userRepository = userRepository;
        this.userProfileMapper = userProfileMapper;
    }

    @Override
    @Transactional(readOnly = true)
    public UserProfileResponse getCurrentUser(Principal principal) {
        return userProfileMapper.toResponse(findCurrentUser(principal));
    }

    @Override
    @Transactional
    public UserProfileResponse updateCurrentUser(Principal principal, UpdateUserProfileRequest request) {
        User user = findCurrentUser(principal);

        if (request.phone() != null) {
            user.setPhone(request.phone());
        }
        if (request.fullName() != null) {
            user.setFullName(NameRules.normalizeName(request.fullName()));
        }
        if (request.avatarUrl() != null) {
            user.setAvatarUrl(request.avatarUrl());
        }
        if (request.preferredCurrency() != null) {
            user.setPreferredCurrency(normalizeCurrency(request.preferredCurrency()));
        }
        if (request.locale() != null) {
            user.setLocale(request.locale());
        }

        return userProfileMapper.toResponse(userRepository.save(user));
    }

    private User findCurrentUser(Principal principal) {
        String email = currentUserEmail(principal);
        User user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new ResourceNotFoundException("Current user profile was not found"));
        if (user.getStatus() != com.budgetme.common.enums.UserStatus.ACTIVE) {
            // BE-045: zero-cost check, the row is loaded anyway; a token of an account deactivated after issue is refused.
            throw new UnauthorizedException("Authentication required");
        }
        return user;
    }

    private String currentUserEmail(Principal principal) {
        if (principal == null || principal.getName() == null || principal.getName().isBlank()) {
            throw new UnauthorizedException("Authenticated user is required");
        }
        return principal.getName().trim();
    }

    private String normalizeCurrency(String preferredCurrency) {
        return preferredCurrency == null ? null : preferredCurrency.toUpperCase();
    }
}
