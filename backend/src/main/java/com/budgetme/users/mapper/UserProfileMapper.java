package com.budgetme.users.mapper;

import com.budgetme.users.dto.UserProfileResponse;
import com.budgetme.users.entity.User;
import org.springframework.stereotype.Component;

@Component
public class UserProfileMapper {

    public UserProfileResponse toResponse(User user) {
        return new UserProfileResponse(
                user.getId(),
                user.getEmail(),
                user.getPhone(),
                user.getFullName(),
                user.getAvatarUrl(),
                user.getStatus(),
                user.isEmailVerified(),
                user.getPreferredCurrency(),
                user.getLocale());
    }
}
