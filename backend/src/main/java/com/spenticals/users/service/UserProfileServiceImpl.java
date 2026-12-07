package com.spenticals.users.service;

import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.DuplicateKeys;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.common.text.NameRules;
import com.spenticals.common.text.PhoneRules;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.users.dto.UpdateUserProfileRequest;
import com.spenticals.users.dto.UserProfileResponse;
import com.spenticals.users.entity.User;
import com.spenticals.users.mapper.UserProfileMapper;
import com.spenticals.users.repository.UserRepository;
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
            if (request.phone().isBlank()) {
                user.setPhone(null); // an empty value clears the number
            } else {
                String phone = PhoneRules.normalize(request.phone());
                if (!phone.equals(user.getPhone()) && userRepository.existsByPhone(phone)) {
                    throw new ConflictException(DuplicateKeys.PHONE_MESSAGE);
                }
                user.setPhone(phone);
            }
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

        try {
            return userProfileMapper.toResponse(userRepository.saveAndFlush(user));
        } catch (org.springframework.dao.DataIntegrityViolationException race) {
            throw DuplicateKeys.toConflict(race);
        }
    }

    private User findCurrentUser(Principal principal) {
        String email = currentUserEmail(principal);
        User user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new ResourceNotFoundException("Current user profile was not found"));
        if (user.getStatus() != com.spenticals.common.enums.UserStatus.ACTIVE) {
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
