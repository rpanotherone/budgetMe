package com.spenticals.users.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class CurrentUserServiceTest {

    @Mock
    private UserRepository userRepository;

    private User user(UserStatus status) {
        User u = new User();
        u.setEmail("user@example.com");
        u.setStatus(status);
        return u;
    }

    @Test
    void resolvesTheActiveUserByTheTrimmedPrincipalName() {
        User u = user(UserStatus.ACTIVE);
        when(userRepository.findByEmailIgnoreCase("user@example.com")).thenReturn(Optional.of(u));
        assertThat(new CurrentUserService(userRepository).requireActiveUser(() -> " user@example.com ")).isSameAs(u);
    }

    @Test
    void missingBlankUnknownAndInactiveUsersAreAll401() {
        CurrentUserService service = new CurrentUserService(userRepository);
        assertThatThrownBy(() -> service.requireActiveUser(null)).isInstanceOf(UnauthorizedException.class);
        assertThatThrownBy(() -> service.requireActiveUser(() -> null)).isInstanceOf(UnauthorizedException.class);
        assertThatThrownBy(() -> service.requireActiveUser(() -> "  ")).isInstanceOf(UnauthorizedException.class);
        when(userRepository.findByEmailIgnoreCase("ghost@example.com")).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.requireActiveUser(() -> "ghost@example.com")).isInstanceOf(UnauthorizedException.class);
        for (UserStatus s : new UserStatus[] {UserStatus.INACTIVE, UserStatus.BANNED}) {
            when(userRepository.findByEmailIgnoreCase("user@example.com")).thenReturn(Optional.of(user(s)));
            assertThatThrownBy(() -> service.requireActiveUser(() -> "user@example.com"))
                    .isInstanceOf(UnauthorizedException.class);
        }
    }
}
