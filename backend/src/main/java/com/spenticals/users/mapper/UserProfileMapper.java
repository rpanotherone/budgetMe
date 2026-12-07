package com.spenticals.users.mapper;

import com.spenticals.users.dto.UserProfileResponse;
import com.spenticals.users.entity.User;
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
