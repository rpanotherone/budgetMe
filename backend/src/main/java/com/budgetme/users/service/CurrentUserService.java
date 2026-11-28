package com.budgetme.users.service;

import com.budgetme.common.enums.UserStatus;
import com.budgetme.common.exception.UnauthorizedException;
import com.budgetme.users.entity.User;
import com.budgetme.users.repository.UserRepository;
import java.security.Principal;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Resolves the authenticated {@link Principal} (its name is the user's e-mail, as everywhere else) to the ACTIVE user
 * row. Feature modules use this instead of repeating the lookup. A token whose user no longer exists or is not
 * active is answered with 401 (BE-045).
 */
@Service
public class CurrentUserService {

    private final UserRepository userRepository;

    public CurrentUserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Transactional(readOnly = true)
    public User requireActiveUser(Principal principal) {
        if (principal == null || principal.getName() == null || principal.getName().isBlank()) {
            throw new UnauthorizedException("Authenticated user is required");
        }
        User user = userRepository.findByEmailIgnoreCase(principal.getName().trim())
                .orElseThrow(() -> new UnauthorizedException("Authentication required"));
        if (user.getStatus() != UserStatus.ACTIVE) {
            throw new UnauthorizedException("Authentication required");
        }
        return user;
    }
}
